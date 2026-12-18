part of 'school_repository.dart';

/// The prototype diary over the on-device store: the reference items, the
/// fractions worksheet waiting for a check, and items added here.
class MockSchoolRepository implements SchoolRepository {
  const MockSchoolRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  /// The reference worksheet a parent checks.
  static const worksheet = SchoolItem(
    'fractions',
    'hw',
    'school.worksheet_title',
    'Tobi',
    'school.worksheet_detail',
    'wk',
    done: true,
  );

  Future<LocalWorkspace> _space(String id) async =>
      (await _directory()).workspaces.firstWhere((w) => w.id == id);

  @override
  Future<SchoolDiary> load(String workspaceId) async {
    final space = await _space(workspaceId);
    final items = [
      for (final r in schoolExamples)
        space.records.any(
              (p) =>
                  p.fields['schoolId'] == r.id &&
                  p.status == WorkspaceStatus.done,
            )
            ? r.toggle()
            : r,
      for (final record in space.records.where(
        (r) => r.fields['schoolAdded'] == 'true',
      ))
        _added(record),
    ];
    final review = space.records
        .where((r) => r.id.endsWith('fractions'))
        .firstOrNull;
    final checked =
        review != null && review.status != WorkspaceStatus.submitted;
    final household = space.items(WorkspaceSection.household);
    return SchoolDiary(
      items: items,
      checks: [if (!checked) worksheet],
      children: [
        for (final m in household)
          if (m.fields['householdRole'] == 'child')
            (name: m.title.split(' ').first, id: null, photo: null),
      ],
      head:
          household
              .where((m) => m.fields['householdRole'] == 'head')
              .firstOrNull
              ?.title ??
          space.name,
      members: [
        for (final m in household) (name: m.title, id: null, photo: null),
      ],
    );
  }

  /// An item added in the preview, with the fields the sheet collected.
  static SchoolItem _added(WorkspaceRecord record) {
    final f = record.fields;
    final due = record.date;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final done = record.status == WorkspaceStatus.done;
    return SchoolItem(
      record.id,
      record.group,
      record.title,
      record.person,
      due == null ? 'school.nov27' : '',
      switch (due) {
        final d? when !done && d.isBefore(today) => 'od',
        final d? when d.difference(today).inDays >= 7 => 'later',
        _ => 'wk',
      },
      subject: f['subject'] ?? '',
      note: record.notes,
      done: done,
      due: due,
      keyed: due == null,
      time: f['time'] ?? '',
      place: f['place'] ?? '',
      amount: num.tryParse(f['amount'] ?? ''),
      checker: f['checker'] ?? '',
    );
  }

  @override
  Future<SchoolItem> setDone(
    String workspaceId,
    SchoolItem item,
    bool done,
  ) async {
    final saved = (await _space(workspaceId)).records
        .where((r) => r.fields['schoolId'] == item.id || r.id == item.id)
        .firstOrNull;
    final status = done ? WorkspaceStatus.done : WorkspaceStatus.todo;
    await _store.saveRecord(
      workspaceId,
      // Keep what the item was saved with; only its status changes.
      saved?.copyWith(
            status: status,
            fields: {...saved.fields, 'schoolId': item.id},
          ) ??
          WorkspaceRecord(
            id: '',
            section: WorkspaceSection.school,
            title: item.title,
            points: 0,
            person: item.child,
            status: status,
            fields: {'schoolId': item.id},
          ),
    );
    return item.copyWith(done: done, check: SchoolCheck.none);
  }

  @override
  Future<SchoolItem> review(
    String workspaceId,
    SchoolItem item, {
    required bool approve,
    String note = '',
  }) async {
    final space = await _space(workspaceId);
    final record = space.records
        .where((r) => r.id.endsWith('fractions'))
        .firstOrNull;
    if (record != null) {
      await _store.updateRecord(
        workspaceId,
        record.id,
        (r) => r.copyWith(
          status: approve ? WorkspaceStatus.done : WorkspaceStatus.returned,
        ),
      );
    }
    if (approve) {
      await _store.saveRecord(
        workspaceId,
        const WorkspaceRecord(
          id: '',
          section: WorkspaceSection.school,
          title: 'Fractions worksheet checked',
          person: 'Tobi',
          status: WorkspaceStatus.done,
          points: 15,
          fields: {'schoolAward': 'fractions'},
        ),
      );
    }
    return item.copyWith(
      check: approve ? SchoolCheck.checked : SchoolCheck.redo,
      done: approve,
    );
  }

  @override
  Future<SchoolItem> add(String workspaceId, SchoolDraft draft) async {
    final d = draft.normalized();
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.school,
        title: d.title,
        points: 0,
        person: d.child?.name ?? '',
        group: d.type,
        date: d.due,
        notes: d.note,
        fields: {
          'schoolAdded': 'true',
          if (d.subject.isNotEmpty) 'subject': d.subject,
          'time': ?d.time,
          if (d.place.isNotEmpty) 'place': d.place,
          if (d.amount case final amount?) 'amount': '$amount',
          'checker': ?d.checker?.name,
        },
      ),
    );
    return _added((await _space(workspaceId)).records.last);
  }
}
