part of 'journal_repository.dart';

/// The prototype's notes. New notes and pins last for the session.
class MockJournalRepository implements JournalRepository {
  var _next = 0;

  late final List<JournalNote> _notes = () {
    final now = DateTime.now();
    JournalNote note(
      String id,
      String title,
      String body,
      String color, {
      bool pinned = false,
      DateTime? remindAt,
    }) => JournalNote(
      id: id,
      title: title,
      body: body,
      color: color,
      pinned: pinned,
      remindAt: remindAt,
      updatedAt: now,
    );
    return [
      note(
        'mock-1',
        'Hiring plan',
        'Check in with Ibrahim about the backend shortlist.',
        'violet',
        pinned: true,
      ),
      note(
        'mock-2',
        'Portal review',
        'Bring the severity ranking and clips to standup.',
        'lime',
      ),
      note(
        'mock-3',
        'Tunde’s birthday',
        'Cake at lunch. Bring the card.',
        'rose',
        remindAt: DateTime(now.year, now.month, now.day + 1, 9),
      ),
      note(
        'mock-4',
        'Sprint 14 retro',
        'Ask for feedback on the review queue.',
        'sky',
      ),
    ];
  }();

  @override
  Future<JournalNote> byId(String id) async =>
      _notes.firstWhere((n) => n.id == id);
  @override
  Future<JournalNote> clearReminder(
    JournalNote note, {
    required bool dismiss,
  }) => update(note, (
    title: note.title,
    body: note.body,
    color: note.color,
    remindAt: null,
  ));
  @override
  Future<List<JournalNote>> notes() async => List.of(_notes);

  /// Archived and trashed notes, for the preview's other shelves.
  final _shelved = <JournalNote, JournalShelf>{};

  @override
  Future<List<JournalNote>> shelf(
    JournalShelf shelf, {
    String search = '',
  }) async {
    final term = search.trim().toLowerCase();
    return [
      for (final n
          in shelf == JournalShelf.active
              ? _notes
              : [
                  for (final e in _shelved.entries)
                    if (e.value == shelf) e.key,
                ])
        if ('${n.title} ${n.body}'.toLowerCase().contains(term)) n,
    ];
  }

  void _move(JournalNote note, JournalShelf to) {
    _notes.removeWhere((n) => n.id == note.id);
    _shelved.removeWhere((n, _) => n.id == note.id);
    if (to == JournalShelf.active) {
      _notes.insert(0, note);
    } else {
      _shelved[note.pin(false)] = to;
    }
  }

  @override
  Future<void> archive(JournalNote note, {required bool archived}) async =>
      _move(note, archived ? JournalShelf.archived : JournalShelf.active);
  @override
  Future<void> trash(JournalNote note) async =>
      _move(note, JournalShelf.trashed);
  @override
  Future<void> restore(JournalNote note) async =>
      _move(note, JournalShelf.active);
  @override
  Future<void> deleteForever(JournalNote note) async =>
      _shelved.removeWhere((n, _) => n.id == note.id);
  @override
  Future<void> emptyTrash() async =>
      _shelved.removeWhere((_, shelf) => shelf == JournalShelf.trashed);
  @override
  Future<JournalNote> snooze(JournalNote note, int minutes) => update(note, (
    title: note.title,
    body: note.body,
    color: note.color,
    remindAt: DateTime.now().add(Duration(minutes: minutes)),
  ));

  @override
  Future<JournalNote> create(NoteDraft draft) async {
    final note = JournalNote(
      id: 'mock-new-${_next++}',
      title: draft.title,
      body: draft.body,
      color: draft.color,
      remindAt: draft.remindAt,
      updatedAt: DateTime.now(),
    );
    _notes.insert(0, note);
    return note;
  }

  @override
  Future<JournalNote> update(JournalNote note, NoteDraft draft) async {
    final updated = JournalNote(
      id: note.id,
      title: draft.title,
      body: draft.body,
      color: draft.color,
      pinned: note.pinned,
      remindAt: draft.remindAt,
      updatedAt: DateTime.now(),
    );
    final i = _notes.indexWhere((n) => n.id == note.id);
    if (i >= 0) _notes[i] = updated;
    return updated;
  }

  @override
  Future<JournalNote> pin(JournalNote note, bool pinned) async {
    final updated = note.pin(pinned);
    final i = _notes.indexWhere((n) => n.id == note.id);
    if (i >= 0) _notes[i] = updated;
    return updated;
  }
}
