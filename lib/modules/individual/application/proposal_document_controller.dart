import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../authentication/application/account_session.dart';
import '../../files/data/files_repository.dart';
import '../../files/domain/file_item.dart';
import '../../workspace/application/workspace_writer.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/proposal_documents_repository.dart';
import '../domain/proposal_attachment.dart';
import '../domain/proposal_document.dart';
import '../domain/proposal_page_layout.dart';
import 'individual_space.dart';

typedef ProposalEditorArgs = (String, WorkspaceRecord?);

class OpenProposal {
  const OpenProposal({
    required this.record,
    required this.document,
    required this.content,
    required this.layout,
    this.saving = false,
    this.uploading = false,
  });

  factory OpenProposal.fromDocument(
    WorkspaceRecord? record,
    ProposalDocument document,
  ) => OpenProposal(
    record: record,
    document: document,
    content: splitProposalContent(document),
    layout: document.layout,
  );

  final WorkspaceRecord? record;
  final ProposalDocument document;
  final ProposalContent content;
  final Map<String, Object?> layout;
  final bool saving, uploading;
  bool get busy => saving || uploading;

  OpenProposal copyWith({
    WorkspaceRecord? record,
    ProposalContent? content,
    Map<String, Object?>? layout,
    bool? saving,
    bool? uploading,
  }) => OpenProposal(
    record: record ?? this.record,
    document: document,
    content: content ?? this.content,
    layout: layout ?? this.layout,
    saving: saving ?? this.saving,
    uploading: uploading ?? this.uploading,
  );
}

final proposalDocumentControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ProposalDocumentController, OpenProposal, ProposalEditorArgs>(
      ProposalDocumentController.new,
      retry: (_, _) => null,
    );

final proposalWorkspaceFilesProvider =
    FutureProvider.autoDispose<List<FileItem>>(
      (ref) =>
          guardSession(ref, () => ref.watch(filesRepositoryProvider).list()),
      retry: (_, _) => null,
    );

final proposalImagePickerProvider = Provider<Future<PickedFile?> Function()>(
  (ref) => MediaService.pickLocalImage,
);

class ProposalDocumentController extends AsyncNotifier<OpenProposal> {
  ProposalDocumentController(this.args);
  final ProposalEditorArgs args;
  ProposalUploadPolicy? _uploadPolicy;

  ProposalDocumentsRepository get _repository =>
      ref.read(proposalDocumentsRepositoryProvider);

  @override
  Future<OpenProposal> build() async {
    final (workspaceId, record) = args;
    final repository = ref.watch(proposalDocumentsRepositoryProvider);
    if (record == null) {
      ref.watch(individualSpaceProvider(workspaceId).notifier);
    }
    final document = record == null
        ? const ProposalDocument.blank()
        : await guardSession(ref, () => repository.open(workspaceId, record));
    return OpenProposal.fromDocument(record, document);
  }

  void editHtml(String html) {
    final opened = state.value;
    if (opened == null || opened.saving) return;
    state = AsyncData(
      opened.copyWith(
        content: (html: html, attachments: opened.content.attachments),
      ),
    );
  }

  void setMargins(ProposalMargins? margins) {
    final opened = state.value;
    if (opened == null || opened.saving) return;
    if (margins != null && !margins.fits(opened.layout)) {
      throw ProposalEditError.invalidMargins;
    }
    final layout = {...opened.layout}..remove('margin_mm');
    state = AsyncData(
      opened.copyWith(layout: margins?.applyTo(layout) ?? layout),
    );
  }

  void attachWorkspaceFile(FileItem file) =>
      _attach(ProposalAttachment(file.id, name: file.name));

  void _attach(ProposalAttachment attachment) {
    final opened = state.value;
    if (opened == null || opened.saving) return;
    final attachments = {
      for (final item in opened.content.attachments) item.id: item,
    };
    attachments[attachment.id] = attachment;
    state = AsyncData(
      opened.copyWith(
        content: (
          html: opened.content.html,
          attachments: attachments.values.toList(growable: false),
        ),
      ),
    );
  }

  void removeAttachment(String id) {
    final opened = state.value;
    if (opened == null ||
        opened.saving ||
        embeddedProposalFileIds(opened.content.html).contains(id)) {
      return;
    }
    state = AsyncData(
      opened.copyWith(
        content: (
          html: opened.content.html,
          attachments: opened.content.attachments
              .where((file) => file.id != id)
              .toList(),
        ),
      ),
    );
  }

  Future<void> uploadImage() async {
    final opened = state.value;
    if (opened == null || opened.busy) return;
    state = AsyncData(opened.copyWith(uploading: true));
    try {
      final picker = ref.read(proposalImagePickerProvider);
      final PickedFile? file;
      try {
        file = await picker();
      } on Exception {
        throw ProposalEditError.filePicker;
      }
      final selected = file;
      if (selected == null || !ref.mounted) return;
      final repository = _repository;
      final policy =
          _uploadPolicy ??
          await guardSession<ProposalUploadPolicy>(
            ref,
            repository.uploadPolicy,
          );
      _uploadPolicy = policy;
      final extension = selected.name.split('.').last.toLowerCase();
      if (!policy.extensions.contains(extension)) {
        throw ProposalEditError.unsupportedImage;
      }
      if (selected.size > policy.maxBytes) {
        throw ProposalEditError.imageTooLarge;
      }
      if (!ref.mounted) return;
      final uploaded = await guardSession(
        ref,
        () => repository.uploadImage(args.$1, selected),
      );
      if (ref.mounted) _attach(uploaded);
    } finally {
      if (ref.mounted) {
        final latest = state.value;
        if (latest != null) {
          state = AsyncData(latest.copyWith(uploading: false));
        }
      }
    }
  }

  Future<void> save(WorkspaceRecord draft) async {
    final opened = state.value;
    if (opened == null || opened.busy) throw const WorkspaceChangeUnavailable();
    final content = opened.content;
    final original = splitProposalContent(opened.document);
    if (content.html != original.html && !proposalHtmlIsSafe(content.html)) {
      throw ProposalEditError.unsafeHtml;
    }
    final next = opened.document.copyWith(
      html: proposalHtmlWithAttachments(content.html, content.attachments),
      layout: opened.layout,
      fileIds: {
        for (final file in content.attachments) file.id,
        ...embeddedProposalFileIds(content.html),
      }.toList(),
    );
    if (args.$2 != null &&
        next.html == opened.document.html &&
        mapEquals(next.layout, opened.document.layout) &&
        listEquals(next.fileIds, opened.document.fileIds)) {
      return;
    }

    var current = opened;
    final keepAlive = ref.keepAlive();
    state = AsyncData(opened.copyWith(saving: true));
    try {
      final repository = _repository;
      final record =
          opened.record ??
          await ref
              .read(individualSpaceProvider(args.$1).notifier)
              .addAndFind(draft);
      current = opened.copyWith(record: record);
      final saved = await guardSession(
        ref,
        () => repository.save(args.$1, record, next),
      );
      current = OpenProposal.fromDocument(record, saved);
    } finally {
      if (ref.mounted) state = AsyncData(current);
      keepAlive.close();
    }
  }
}
