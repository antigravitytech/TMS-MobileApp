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
        SchoolItem(
          record.id,
          record.group,
          record.title,
          record.person,
          'school.nov27',
          'wk',
          done: record.status == WorkspaceStatus.done,
        ),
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
            (name: m.title.split(' ').first, id: null),
      ],
      head:
          household
              .where((m) => m.fields['householdRole'] == 'head')
              .firstOrNull
              ?.title ??
          space.name,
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
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: saved?.id ?? '',
        section: WorkspaceSection.school,
        title: item.title,
        points: saved?.points ?? 0,
        person: item.child,
        status: done ? WorkspaceStatus.done : WorkspaceStatus.todo,
        fields: {...?(saved?.fields), 'schoolId': item.id},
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
  Future<SchoolItem> add(
    String workspaceId,
    String type,
    String title,
    SchoolChild? child,
  ) async {
    final person = child?.name ?? 'Tobi';
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.school,
        title: title,
        points: 0,
        person: person,
        group: type,
        fields: {'schoolAdded': 'true'},
      ),
    );
    final id = (await _space(workspaceId)).records.last.id;
    return SchoolItem(id, type, title, person, 'school.nov27', 'wk');
  }
}
