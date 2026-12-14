import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/note.dart';

part 'live_journal_repository.dart';
part 'mock_journal_repository.dart';

final journalRepositoryProvider = Provider<JournalRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) return MockJournalRepository();
  return LiveJournalRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

abstract class JournalRepository {
  /// My active notes, pinned first then most recently changed.
  Future<List<JournalNote>> notes();
  Future<JournalNote> byId(String id);
  Future<JournalNote> clearReminder(JournalNote note, {required bool dismiss});
  Future<JournalNote> create(NoteDraft draft);
  Future<JournalNote> pin(JournalNote note, bool pinned);

  /// Saves edits to [note], then schedules or clears its reminder when the
  /// draft's reminder differs.
  Future<JournalNote> update(JournalNote note, NoteDraft draft);

  /// The notes on [shelf] whose title or body contains [search].
  Future<List<JournalNote>> shelf(JournalShelf shelf, {String search = ''});

  /// Files a note in the archive (unpinning it), or brings it back.
  Future<void> archive(JournalNote note, {required bool archived});
  Future<void> trash(JournalNote note);

  /// Brings a note back from the trash to my notes.
  Future<void> restore(JournalNote note);
  Future<void> deleteForever(JournalNote note);
  Future<void> emptyTrash();

  /// Rings the reminder again in [minutes].
  Future<JournalNote> snooze(JournalNote note, int minutes);
}
