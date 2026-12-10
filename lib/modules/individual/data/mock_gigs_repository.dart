part of 'gigs_repository.dart';

/// Gigs kept in the on-device workspace store.
class MockGigsRepository implements GigsRepository {
  const MockGigsRepository(this._store, this._directory);

  final LocalWorkspaces _store;
  final Future<WorkspaceDirectory> Function() _directory;

  Future<LocalWorkspace> _space(String id) async =>
      (await _directory()).workspaces.firstWhere((w) => w.id == id);

  @override
  Future<List<WorkspaceRecord>> gigs(String workspaceId) async =>
      (await _space(workspaceId)).items(WorkspaceSection.gigs).toList();

  @override
  Future<WorkspaceRecord> start(String workspaceId, GigDraft draft) async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final before = (await gigs(workspaceId)).map((g) => g.id).toSet();
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.gigs,
        title: draft.name,
        notes: draft.description,
        person: draft.client,
        points: 0,
        status: WorkspaceStatus.inProgress,
        fields: {
          'health': 'ontrack',
          'mode': 'simple',
          for (final (i, offset) in gigMilestoneOffsets.indexed)
            'm$i': day.add(Duration(days: offset)).toIso8601String(),
        },
        todos: {for (final m in draft.milestones) m: false},
      ),
    );
    return (await gigs(workspaceId)).firstWhere((g) => !before.contains(g.id));
  }

  /// Keeps the gig on the device with its milestones; the plan itself
  /// lives only on the server.
  @override
  Future<WorkspaceRecord> create(String workspaceId, GigPlan plan) async {
    final before = (await gigs(workspaceId)).map((g) => g.id).toSet();
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.gigs,
        title: plan.project.name,
        notes: plan.project.description,
        points: 0,
        status: WorkspaceStatus.inProgress,
        fields: {
          'health': 'ontrack',
          'mode': 'simple',
          for (final (i, m) in plan.milestones.indexed)
            if (m.due != null) 'm$i': m.due!.toIso8601String(),
        },
        todos: {for (final m in plan.milestones) m.name: false},
      ),
    );
    return (await gigs(workspaceId)).firstWhere((g) => !before.contains(g.id));
  }

  @override
  Future<WorkspaceRecord> toggleMilestone(
    String workspaceId,
    WorkspaceRecord gig,
    String milestone,
  ) async {
    await _store.updateRecord(workspaceId, gig.id, (r) {
      final todos = {...r.todos, milestone: !(r.todos[milestone] ?? false)};
      final fields = {...r.fields}..remove('progress');
      return r.copyWith(todos: todos, fields: fields);
    });
    return (await gigs(workspaceId)).firstWhere((g) => g.id == gig.id);
  }

  /// Rewrites the stored gig. Milestones keep their ticks by name.
  @override
  Future<WorkspaceRecord> save(
    String workspaceId,
    WorkspaceRecord gig,
    GigEdit edit,
  ) async {
    final milestone = RegExp(r'^(m|mid)\d+$');
    await _store.saveRecord(
      workspaceId,
      WorkspaceRecord(
        id: gig.id,
        section: WorkspaceSection.gigs,
        title: edit.name.trim(),
        notes: edit.description.trim(),
        person: gig.person,
        group: gig.group,
        date: gig.date,
        amount: gig.amount,
        paid: gig.paid,
        points: gig.points,
        status: gig.status,
        entries: gig.entries,
        fields: {
          for (final e in gig.fields.entries)
            if (!milestone.hasMatch(e.key) &&
                e.key != 'missing' &&
                e.key != 'progress')
              e.key: e.value,
          'health': edit.atRisk ? 'risk' : 'ontrack',
          for (final (i, m) in edit.milestones.indexed)
            if (m.due != null) 'm$i': m.due!.toIso8601String(),
        },
        todos: {
          for (final m in edit.milestones)
            m.name.trim(): gig.todos[m.name.trim()] ?? false,
        },
      ),
    );
    return (await gigs(workspaceId)).firstWhere((g) => g.id == gig.id);
  }
}
