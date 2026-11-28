import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/application/workspace_writer.dart';
import '../data/individual_space_repository.dart';
import '../data/invoice_documents_repository.dart';
import 'invoice_recovery.dart';

/// One Individual workspace, shared by Gigs, Clients, Invoices, Time,
/// Proposals and Tasks. Loads once; each change replaces it with the
/// server's updated copy instead of reloading.
final individualSpaceProvider = AsyncNotifierProvider.autoDispose
    .family<IndividualSpace, LocalWorkspace, String>(
      IndividualSpace.new,
      retry: (_, _) => null,
    );

class IndividualSpace extends AsyncNotifier<LocalWorkspace>
    implements WorkspaceWriter {
  IndividualSpace(this.workspaceId);
  final String workspaceId;
  Future<void> _pendingWrite = Future.value();

  IndividualSpaceRepository get _repository =>
      ref.read(individualSpaceRepositoryProvider);

  @override
  Future<LocalWorkspace> build() {
    // In mock mode the local store is the source, so follow its changes.
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    return guardSession(
      ref,
      () => ref.watch(individualSpaceRepositoryProvider).load(workspaceId),
    );
  }

  /// Records in one section, in stored order.
  List<WorkspaceRecord> section(WorkspaceSection section) =>
      state.value?.items(section).toList() ?? const [];

  Future<void> _apply(Future<LocalWorkspace> Function() change) async {
    final updated = await guardSession(ref, change);
    if (ref.mounted) state = AsyncData(updated);
  }

  Future<T> _write<T>(Future<T> Function() mutate) {
    final keepAlive = ref.keepAlive();
    final result = _pendingWrite.then((_) async {
      await future;
      if (!ref.mounted) throw const WorkspaceChangeUnavailable();
      return mutate();
    });
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result.whenComplete(keepAlive.close);
  }

  Future<void> add(WorkspaceRecord record) =>
      _write(() => _apply(() => _repository.add(workspaceId, record)));

  Future<WorkspaceRecord> addAndFind(WorkspaceRecord record) =>
      _write(() => _addAndFind(record));

  Future<WorkspaceRecord> _addAndFind(WorkspaceRecord record) async {
    final before = {for (final row in section(record.section)) row.id};
    await _apply(() => _repository.add(workspaceId, record));
    final matches = section(record.section)
        .where((row) => !before.contains(row.id) && row.title == record.title)
        .toList();
    if (matches.length != 1) throw const WorkspaceChangeUnavailable();
    return matches.single;
  }

  Future<void> setStatus(WorkspaceRecord record, WorkspaceStatus status) =>
      _write(
        () => _apply(() => _repository.setStatus(workspaceId, record, status)),
      );

  Future<void> pay(WorkspaceRecord record, int amount) =>
      _write(() => _apply(() => _repository.pay(workspaceId, record, amount)));

  Future<void> remove(WorkspaceRecord record) => _write(() async {
    await _apply(() => _repository.remove(workspaceId, record));
    if (record.section == WorkspaceSection.invoices && _live) {
      await ref
          .read(invoiceRecoveryProvider(workspaceId).notifier)
          .complete(record.id);
    }
  });

  // Invoice documents ---------------------------------------------------

  InvoiceDocumentsRepository get _documents =>
      ref.read(invoiceDocumentsRepositoryProvider);
  bool get _live => ref.read(environmentProvider).isLive;
  String? get _accountId => ref.read(accountSessionProvider)?.id;

  void _ensureAccount(String? accountId) {
    if (!ref.mounted || _accountId != accountId) {
      throw const AccountFailure(NetworkFailureType.cancelled);
    }
  }

  /// Replaces one record in the loaded space without a reload.
  void _replace(WorkspaceRecord record) {
    final space = state.value;
    if (space == null || !ref.mounted) return;
    state = AsyncData(
      space.copyWith(
        records: [
          for (final r in space.records) r.id == record.id ? record : r,
        ],
      ),
    );
  }

  /// Adds the invoice row, then saves its document against the new row.
  /// Returns the saved invoice.
  Future<WorkspaceRecord> createInvoice(WorkspaceRecord invoice) =>
      _write(() async {
        if (!_live) return _addAndFind(invoice);
        final provider = invoiceRecoveryProvider(workspaceId);
        if (ref.read(provider).hasError) ref.invalidate(provider);
        await ref.read(provider.future);
        final recovery = ref.read(provider.notifier);
        final documents = _documents;
        final accountId = _accountId;
        final issued = DateTime.now().toIso8601String().split('T').first;
        final created = await _addAndFind(invoice);
        _ensureAccount(accountId);
        final document = invoice.copyWith(
          id: created.id,
          fields: {...invoice.fields, 'issueDate': issued},
        );
        final stored = await recovery.stage(document);
        _ensureAccount(accountId);
        try {
          await guardSession(ref, () => documents.save(workspaceId, document));
        } on Exception {
          throw InvoiceDocumentPending(document, stored: stored);
        }
        _ensureAccount(accountId);
        await recovery.complete(created.id);
        _ensureAccount(accountId);
        return _cacheCreatedDocument(created, document);
      });

  Future<WorkspaceRecord> retryInvoiceDocument(String id) => _write(() async {
    final row = _find(id);
    final provider = invoiceRecoveryProvider(workspaceId);
    final pending = await ref.read(provider.future);
    final draft = pending[id];
    if (draft == null) return row;
    final documents = _documents;
    final accountId = _accountId;
    WorkspaceRecord? existing;
    try {
      existing = await guardSession(
        ref,
        () => documents.open(workspaceId, row),
      );
    } on AccountFailure catch (error) {
      if (error.type != NetworkFailureType.notFound) rethrow;
    }
    if (existing == null || existing.invoiceLines.isEmpty) {
      _ensureAccount(accountId);
      await guardSession(ref, () => documents.save(workspaceId, draft));
      existing = draft;
    }
    _ensureAccount(accountId);
    await ref.read(provider.notifier).complete(id);
    _ensureAccount(accountId);
    return _cacheCreatedDocument(row, existing);
  });

  WorkspaceRecord _cacheCreatedDocument(
    WorkspaceRecord row,
    WorkspaceRecord document,
  ) {
    final combined = row.copyWith(
      notes: document.notes,
      invoiceLines: document.invoiceLines,
      fields: {...row.fields, ...document.fields},
    );
    _replace(combined);
    return combined;
  }

  /// Saves an existing invoice's lines, discount, VAT, notes and due date.
  Future<void> saveInvoice(WorkspaceRecord invoice) => _write(() async {
    await guardSession(ref, () => _documents.save(workspaceId, invoice));
    _replace(invoice);
  });

  WorkspaceRecord _find(String id) =>
      state.value?.records.where((r) => r.id == id).firstOrNull ??
      (throw const WorkspaceChangeUnavailable());

  // WorkspaceWriter, for the generic section screen ---------------------

  @override
  Future<void> saveRecord(
    String workspaceId,
    WorkspaceRecord record, {
    Iterable<String> alsoAssignTo = const [],
  }) async {
    final invoice = record.section == WorkspaceSection.invoices;
    if (record.id.isEmpty) {
      await (invoice ? createInvoice(record) : add(record));
    } else if (invoice) {
      await saveInvoice(record);
    } else {
      // The space can't edit a saved item.
      throw const WorkspaceChangeUnavailable();
    }
  }

  /// Only status changes reach the server; other edits are refused.
  @override
  Future<void> updateRecord(
    String workspaceId,
    String recordId,
    WorkspaceRecord Function(WorkspaceRecord) change,
  ) async {
    final current = _find(recordId);
    final next = change(current);
    final same =
        next.copyWith(status: current.status).toJson().toString() ==
        current.toJson().toString();
    if (!same || next.status == current.status) {
      throw const WorkspaceChangeUnavailable();
    }
    await setStatus(current, next.status);
  }

  @override
  Future<void> recordPayment(String workspaceId, String recordId, int amount) =>
      pay(_find(recordId), amount);

  @override
  Future<void> removeRecord(String workspaceId, String recordId) =>
      remove(_find(recordId));
}

/// An invoice with its document (lines, discount, VAT, notes), loaded when
/// its preview opens.
final invoiceDocumentProvider = FutureProvider.autoDispose
    .family<WorkspaceRecord, (String, WorkspaceRecord)>(
      (ref, args) => guardSession(
        ref,
        () =>
            ref.read(invoiceDocumentsRepositoryProvider).open(args.$1, args.$2),
      ),
      retry: (_, _) => null,
    );
