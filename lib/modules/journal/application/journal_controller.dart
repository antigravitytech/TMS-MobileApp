import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/journal_repository.dart';
import '../domain/note.dart';

/// Defaults to 9 am on the selected day, or one hour from now if it passed.
DateTime journalReminderTime(DateTime day, DateTime now) {
  final morning = DateTime(day.year, day.month, day.day, 9);
  return morning.isAfter(now) ? morning : now.add(const Duration(hours: 1));
}

/// One shelf's notes, or my notes matching a search.
final journalShelfProvider = FutureProvider.autoDispose
    .family<List<JournalNote>, ({JournalShelf shelf, String search})>(
      (ref, q) => guardSession(
        ref,
        () => ref
            .watch(journalRepositoryProvider)
            .shelf(q.shelf, search: q.search),
      ),
      retry: (_, _) => null,
    );

/// My notes. Writing and pinning update the list without reloading it.
final journalProvider =
    AsyncNotifierProvider.autoDispose<JournalController, List<JournalNote>>(
      JournalController.new,
      retry: (_, _) => null,
    );

class JournalController extends AsyncNotifier<List<JournalNote>> {
  JournalRepository get _repository => ref.read(journalRepositoryProvider);

  @override
  Future<List<JournalNote>> build() =>
      guardSession(ref, () => ref.watch(journalRepositoryProvider).notes());

  Future<void> create(NoteDraft draft) async {
    final note = await guardSession(ref, () => _repository.create(draft));
    if (ref.mounted) _set([note, ...?state.value]);
  }

  Future<void> clearReminder(JournalNote note, {required bool dismiss}) =>
      _replace(() => _repository.clearReminder(note, dismiss: dismiss));
  Future<void> togglePin(JournalNote note) =>
      _replace(() => _repository.pin(note, !note.pinned));

  Future<void> edit(JournalNote note, NoteDraft draft) =>
      _replace(() => _repository.update(note, draft));

  Future<void> snooze(JournalNote note, int minutes) =>
      _replace(() => _repository.snooze(note, minutes));

  /// Archive or trash: the note leaves my notes for another shelf.
  Future<void> archive(JournalNote note) =>
      _shelve(note, () => _repository.archive(note, archived: true));
  Future<void> trash(JournalNote note) =>
      _shelve(note, () => _repository.trash(note));

  /// Back to my notes from the archive or the trash.
  Future<void> restore(JournalNote note, JournalShelf from) => _shelve(
    note,
    () => from == JournalShelf.archived
        ? _repository.archive(note, archived: false)
        : _repository.restore(note),
    reload: true,
  );

  Future<void> deleteForever(JournalNote note) =>
      _shelve(note, () => _repository.deleteForever(note));
  Future<void> emptyTrash() => _shelve(null, _repository.emptyTrash);

  Future<void> _shelve(
    JournalNote? note,
    Future<void> Function() write, {
    bool reload = false,
  }) async {
    await guardSession(ref, write);
    if (!ref.mounted) return;
    ref.invalidate(journalShelfProvider);
    if (reload) return ref.invalidateSelf();
    if (note == null) return;
    _set([
      for (final n in state.value ?? const <JournalNote>[])
        if (n.id != note.id) n,
    ]);
  }

  Future<void> _replace(Future<JournalNote> Function() write) async {
    final updated = await guardSession(ref, write);
    if (!ref.mounted) return;
    _set([
      for (final n in state.value ?? const <JournalNote>[])
        n.id == updated.id ? updated : n,
    ]);
  }

  /// Pinned first, then most recently changed, as the server orders them.
  void _set(List<JournalNote> notes) => state = AsyncData(
    notes..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    }),
  );
}
