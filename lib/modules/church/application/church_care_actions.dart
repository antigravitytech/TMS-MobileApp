part of 'church_services.dart';

/// Units, prayer and first-timer follow-up over `/church/action/`. Managers
/// run every unit action; a unit's leader can post its notices and duties;
/// any member can share, pray for and follow up. The server enforces this.
extension ChurchCareActions on ChurchSpace {
  /// Runs [payload] after confirming the row with [id] still exists in
  /// [rows] of the latest payload.
  Future<void> _onRow(
    Iterable<String> Function(ChurchSnapshot) rows,
    String id,
    Map<String, Object?> payload,
  ) => _withLatest((repo, latest) {
    if (!rows(latest).contains(id)) throw ChurchInputError.changed;
    return repo.act(workspaceId, payload);
  });

  Iterable<String> _units(ChurchSnapshot s) => s.units.map((u) => u.id);
  Iterable<String> _prayers(ChurchSnapshot s) => s.prayers.map((p) => p.id);
  Iterable<String> _firstTimers(ChurchSnapshot s) =>
      s.firstTimers.map((row) => '${row['id']}');

  // Prayer.

  Future<void> addPrayer(
    String input, {
    required bool private,
    required bool anonymous,
    String name = '',
  }) async {
    final text = input.trim();
    if (text.isEmpty) throw ChurchInputError.text;
    await _write(
      (repo) => repo.act(workspaceId, {
        'action': 'add_prayer',
        'text': text,
        'private': private,
        'anonymous': anonymous,
        if (!anonymous && name.trim().isNotEmpty) 'name': name.trim(),
      }),
    );
  }

  /// Toggles my prayer support for a request.
  Future<void> pray(String id) =>
      _onRow(_prayers, id, {'action': 'pray', 'id': id});

  Future<void> answerPrayer(String id, {String testimony = ''}) =>
      _onRow(_prayers, id, {
        'action': 'answer_prayer',
        'id': id,
        if (testimony.trim().isNotEmpty) 'testimony': testimony.trim(),
      });

  // First-timers.

  /// Adds a first-timer from the welcome card. They start as New.
  Future<void> addFirstTimer(FirstTimerDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) throw ChurchInputError.name;
    final day = draft.firstVisit ?? DateTime.now();
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    await _write(
      (repo) => repo.act(workspaceId, {
        'action': 'add_first_timer',
        'first_timer': {
          'name': name,
          'phone': ?text(draft.phone),
          'email': ?text(draft.email),
          'came_with': ?text(draft.cameWith),
          'first_visit': DateFormat(
            'yyyy-MM-dd',
          ).format(DateTime(day.year, day.month, day.day)),
          'interest': ?text(draft.interest),
        },
      }),
    );
  }

  /// Adds a follow-up note to a first-timer's timeline.
  Future<void> addFirstTimerNote(String id, String input) async {
    final text = input.trim();
    if (text.isEmpty) throw ChurchInputError.text;
    await _onRow(_firstTimers, id, {
      'action': 'first_timer_note',
      'id': id,
      'text': text,
    });
  }

  /// Moves a first-timer to [stage] (an index of [firstTimerApiStages]).
  Future<void> setFirstTimerStage(String id, int stage) async {
    if (stage < 0 || stage >= firstTimerApiStages.length) {
      throw ChurchInputError.changed;
    }
    await _onRow(_firstTimers, id, {
      'action': 'first_timer_stage',
      'id': id,
      'stage': firstTimerApiStages[stage],
    });
  }

  /// Assigns follow-up to a member, or clears it with null.
  Future<void> assignFirstTimer(String id, String? followUpId) => _onRow(
    _firstTimers,
    id,
    {'action': 'first_timer_assign', 'id': id, 'follow_up_id': followUpId},
  );

  // Units.

  Future<void> saveUnit({
    ChurchUnit? existing,
    required String name,
    String? icon,
    String description = '',
    String meets = '',
  }) async {
    final title = name.trim();
    if (title.isEmpty) throw ChurchInputError.name;
    final payload = {
      'action': 'save_unit',
      'id': ?existing?.id,
      'name': title,
      'icon': ?(icon ?? existing?.icon),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      if (meets.trim().isNotEmpty) 'meets': meets.trim(),
    };
    if (existing == null) {
      await _write((repo) => repo.act(workspaceId, payload));
    } else {
      await _onRow(_units, existing.id, payload);
    }
  }

  Future<void> deleteUnit(ChurchUnit unit) => _withLatest((repo, latest) {
    final current = latest.units.where((u) => u.id == unit.id).firstOrNull;
    if (current == null || current.name != unit.name) {
      throw ChurchInputError.changed;
    }
    return repo.act(workspaceId, {'action': 'delete_unit', 'id': unit.id});
  });

  /// Replaces the unit's members; the leader is always a member.
  Future<void> setUnitMembers(
    ChurchUnit unit,
    String? leaderId,
    List<String> memberIds,
  ) {
    final ids = {...memberIds, ?leaderId}.toList();
    return _onRow(_units, unit.id, {
      'action': 'unit_members',
      'id': unit.id,
      'leader_id': leaderId,
      'member_ids': ids,
    });
  }

  Future<void> postUnitNotice(
    ChurchUnit unit,
    String input,
    bool urgent,
  ) async {
    final text = input.trim();
    if (text.isEmpty) throw ChurchInputError.text;
    await _onRow(_units, unit.id, {
      'action': 'unit_notice',
      'id': unit.id,
      'text': text,
      'urgent': urgent,
    });
  }

  Future<void> removeUnitNotice(ChurchUnit unit, String noticeId) => _onRow(
    _units,
    unit.id,
    {'action': 'remove_unit_notice', 'id': unit.id, 'notice_id': noticeId},
  );

  Future<void> addDuty(
    ChurchUnit unit, {
    required DateTime date,
    required String duty,
    String? personId,
  }) async {
    final task = duty.trim();
    if (task.isEmpty) throw ChurchInputError.text;
    await _onRow(_units, unit.id, {
      'action': 'add_duty',
      'id': unit.id,
      'date': DateFormat('yyyy-MM-dd').format(date),
      'duty': task,
      'person_id': ?personId,
    });
  }

  Future<void> removeDuty(ChurchUnit unit, String dutyId) => _onRow(
    _units,
    unit.id,
    {'action': 'remove_duty', 'id': unit.id, 'duty_id': dutyId},
  );
}
