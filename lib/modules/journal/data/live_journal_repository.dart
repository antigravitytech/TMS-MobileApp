part of 'journal_repository.dart';

typedef _Json = Map<String, dynamic>;

/// My private journal over `/note`.
class LiveJournalRepository implements JournalRepository {
  const LiveJournalRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  Future<List<JournalNote>> notes() async {
    final page = accountPayload(
      await _network.get<_Json>(
        '/note/list-notes/$_ws/',
        queryParameters: {'state': 'active', 'page_size': 100},
      ),
    );
    return _parse(
      () => [for (final n in (page['items'] as List).cast<_Json>()) _note(n)],
    );
  }

  @override
  Future<JournalNote> create(NoteDraft draft) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/note/create-note/$_ws/',
        data: {
          'title': draft.title,
          'body': draft.body,
          'color': draft.color,
          if (draft.remindAt case final at?)
            'remind_at': at.toUtc().toIso8601String(),
        },
      ),
    );
    return _parse(() => _note(body));
  }

  @override
  Future<JournalNote> pin(JournalNote note, bool pinned) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/note/pin-note/${Uri.encodeComponent(note.id)}/',
        data: {'pinned': pinned},
      ),
    );
    return _parse(() => _note(body));
  }

  @override
  Future<JournalNote> update(JournalNote note, NoteDraft draft) async {
    final id = Uri.encodeComponent(note.id);
    var body = accountPayload(
      await _network.patch<_Json>(
        '/note/update-note/$id/',
        data: {'title': draft.title, 'body': draft.body, 'color': draft.color},
      ),
    );
    if (draft.remindAt != note.remindAt) {
      body = accountPayload(
        draft.remindAt == null
            ? await _network.delete<_Json>('/note/clear-reminder/$id/')
            : await _network.put<_Json>(
                '/note/set-reminder/$id/',
                data: {'remind_at': draft.remindAt!.toUtc().toIso8601String()},
              ),
      );
    }
    return _parse(() => _note(body));
  }

  @override
  Future<JournalNote> byId(String id) async {
    final data = accountPayload(
      await _network.get<_Json>('/note/get-note/${Uri.encodeComponent(id)}/'),
    );
    return _parse(() => _note(data));
  }

  @override
  Future<JournalNote> clearReminder(
    JournalNote note, {
    required bool dismiss,
  }) async {
    final id = Uri.encodeComponent(note.id);
    final data = accountPayload(
      dismiss
          ? await _network.post<_Json>('/note/dismiss-reminder/$id/')
          : await _network.delete<_Json>('/note/clear-reminder/$id/'),
    );
    return _parse(() => _note(data));
  }

  @override
  Future<List<JournalNote>> shelf(
    JournalShelf shelf, {
    String search = '',
  }) async {
    final page = accountPayload(
      await _network.get<_Json>(
        '/note/list-notes/$_ws/',
        queryParameters: {
          'state': shelf.name,
          'page_size': 100,
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      ),
    );
    return _parse(
      () => [for (final n in (page['items'] as List).cast<_Json>()) _note(n)],
    );
  }

  String _id(JournalNote note) => Uri.encodeComponent(note.id);

  @override
  Future<void> archive(JournalNote note, {required bool archived}) async =>
      accountPayload(
        await _network.post<Object>(
          '/note/archive-note/${_id(note)}/',
          data: {'archived': archived},
        ),
      );

  @override
  Future<void> trash(JournalNote note) async => accountPayload(
    await _network.post<Object>('/note/trash-note/${_id(note)}/'),
  );

  @override
  Future<void> restore(JournalNote note) async => accountPayload(
    await _network.post<Object>('/note/restore-note/${_id(note)}/'),
  );

  @override
  Future<void> deleteForever(JournalNote note) async => accountPayload(
    await _network.delete<Object>('/note/delete-note/${_id(note)}/'),
  );

  @override
  Future<void> emptyTrash() async =>
      accountPayload(await _network.post<Object>('/note/empty-trash/$_ws/'));

  @override
  Future<JournalNote> snooze(JournalNote note, int minutes) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/note/snooze-reminder/${_id(note)}/',
        data: {'snooze_minutes': minutes},
      ),
    );
    return _parse(() => _note(body));
  }

  static JournalNote _note(_Json n) {
    final color = n['color'] as String? ?? 'amber';
    return JournalNote(
      id: n['id'] as String,
      title: n['title'] as String? ?? '',
      body: n['body'] as String? ?? '',
      color: noteColors.contains(color) ? color : 'slate',
      pinned: n['pinned'] == true,
      remindAt: n['reminder_state'] == 'done'
          ? null
          : DateTime.tryParse(n['remind_at'] as String? ?? '')?.toLocal(),
      updatedAt: DateTime.parse(n['updated_at'] as String).toLocal(),
    );
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
