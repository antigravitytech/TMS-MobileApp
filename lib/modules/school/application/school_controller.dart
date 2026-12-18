import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../authentication/application/account_session.dart';
import '../data/school_items.dart';
import '../data/school_repository.dart';

export '../data/school_repository.dart'
    show SchoolChild, SchoolDiary, SchoolDraft, SchoolAddOutcome;

/// The school diary and its active child filter. Actions replace the changed
/// item with the server's copy.
final schoolControllerProvider = ChangeNotifierProvider.autoDispose
    .family<SchoolController, String>(
      (ref, id) => SchoolController(
        id,
        ref.read(schoolRepositoryProvider),
        <T>(Future<T> Function() call) => guardSession(ref, call),
      ),
    );

/// Runs a request and signs out when the session has expired.
typedef SessionGuard = Future<T> Function<T>(Future<T> Function() call);

class SchoolController extends ChangeNotifier {
  SchoolController(this.workspaceId, this._repository, this._guard) {
    ready = load();
  }

  final String workspaceId;
  final SchoolRepository _repository;
  final SessionGuard _guard;

  /// Completes once the first load has finished, successfully or not.
  late Future<void> ready;

  SchoolDiary? _diary;
  Future<void>? _loading;
  Object? error;
  String child = '';
  bool busy = false, disposed = false;

  bool get loading => _diary == null && error == null;
  bool get loadFailed => _diary == null && error != null;
  List<SchoolItem> get items => _diary?.items ?? const [];
  List<SchoolChild> get children => _diary?.children ?? const [];
  String get head => _diary?.head ?? '';

  /// Everyone who can be asked to check an item.
  List<SchoolChild> get members => _diary?.members ?? const [];

  /// The profile photo of a child or member, found by display name.
  String? photoOf(String name) => [
    ...children,
    ...members,
  ].where((p) => p.name == name && p.photo != null).firstOrNull?.photo;

  /// The child chosen in the filter, if any: the sheet's default "For".
  SchoolChild? get selectedChild =>
      children.where((c) => c.name == child).firstOrNull;

  /// Work waiting for a parent's check, for the chosen child.
  List<SchoolItem> get checks => [
    for (final i in _diary?.checks ?? const <SchoolItem>[])
      if (child.isEmpty || i.child.isEmpty || i.child == child) i,
  ];

  /// Work waiting for a parent's check, for every child.
  int get pendingChecks => _diary?.checks.length ?? 0;

  /// Whether there's nothing left to check.
  bool get checked => checks.isEmpty;

  List<SchoolItem> get visible => items
      .where((r) => child.isEmpty || r.child.isEmpty || r.child == child)
      .toList();

  void _notify() {
    if (!disposed) notifyListeners();
  }

  Future<void> load() {
    if (busy) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    error = null;
    _notify();
    try {
      _diary = await _guard(() => _repository.load(workspaceId));
    } catch (e) {
      error = e;
    }
    _notify();
  }

  void select(String value) {
    child = value;
    _notify();
  }

  Future<bool> _save(Future<SchoolItem> Function() action) async {
    final diary = _diary;
    if (busy || diary == null) return false;
    busy = true;
    _notify();
    try {
      await _loading;
      if (disposed) return false;
      final saved = await _guard(action);
      _diary = (_diary ?? diary).withItem(saved);
      return true;
    } catch (_) {
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Marks an item done, or reopens it. Live items refuse when I'm not
  /// the child, its creator or a parent.
  Future<bool> toggle(SchoolItem item) async {
    if (!item.canMarkDone) return false;
    return _save(() => _repository.setDone(workspaceId, item, !item.done));
  }

  /// Checks [item]: "Looks good" or "Do it again" with an optional note.
  Future<bool> reviewItem(
    SchoolItem item, {
    required bool approve,
    String note = '',
  }) => _save(
    () => _repository.review(workspaceId, item, approve: approve, note: note),
  );

  /// Checks the first item waiting for a check.
  Future<bool> review(bool approve) async {
    final next = checks.firstOrNull;
    if (next == null) return false;
    return reviewItem(next, approve: approve);
  }

  /// Saves a new item from the Add to school sheet. It needs a title of at
  /// least two characters, like the web form, and a fee of zero or more.
  Future<SchoolAddOutcome> add(SchoolDraft draft) async {
    final d = draft.normalized();
    if (d.title.length < 2) return SchoolAddOutcome.needTitle;
    if (d.amount case final amount? when amount < 0 || !amount.isFinite) {
      return SchoolAddOutcome.invalidAmount;
    }
    return await _save(() => _repository.add(workspaceId, d))
        ? SchoolAddOutcome.added
        : SchoolAddOutcome.failed;
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
