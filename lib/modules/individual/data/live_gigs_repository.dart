part of 'gigs_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Gigs are my projects; their milestones come from each project.
class LiveGigsRepository implements GigsRepository {
  const LiveGigsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String _ws(String id) {
    final ws = workspace;
    if (ws == null || ws.id != id) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(ws.id);
  }

  static List<_Json> _items(Object? body) => switch (body) {
    final List list => list.cast<_Json>(),
    final Map map => (map['items'] as List).cast<_Json>(),
    _ => throw const FormatException(),
  };

  Future<List<_Json>> _milestones(String projectId) async => _parse(
    () async => _items(
      accountPayload(
        await _network.get<Object?>(
          '/project/list-milestones/${Uri.encodeComponent(projectId)}/',
          queryParameters: {'page_size': 100},
        ),
      ),
    ),
  );

  @override
  Future<List<WorkspaceRecord>> gigs(String workspaceId) async {
    final projects = await _parse(
      () async => _items(
        accountPayload(
          await _network.get<Object?>(
            '/project/list-projects/${_ws(workspaceId)}/',
            queryParameters: {'mine': true, 'page_size': 100},
          ),
        ),
      ),
    );
    // One milestone request per gig, all at once.
    final milestones = await Future.wait([
      for (final p in projects) _milestones(p['id'] as String),
    ]);
    return _parse(
      () => [
        for (final (i, p) in projects.indexed) gigFromJson(p, milestones[i]),
      ],
    );
  }

  @override
  Future<WorkspaceRecord> start(String workspaceId, GigDraft draft) async {
    final ws = _ws(workspaceId);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String day(int offset) =>
        today.add(Duration(days: offset)).toIso8601String().split('T').first;
    final project = accountPayload(
      await _network.post<_Json>(
        '/project/create-project/$ws/',
        data: {
          'name': draft.name,
          if (draft.description.isNotEmpty) 'description': draft.description,
          'health': 'on_track',
          'start_date': day(0),
          'target_date': day(gigMilestoneOffsets.last),
        },
      ),
    );
    final (created, missing) = await _addMilestones(project['id'] as String, [
      for (final (i, name) in draft.milestones.indexed)
        (
          id: null,
          name: name,
          due: today.add(Duration(days: gigMilestoneOffsets[i])),
        ),
    ]);
    final gig = _parse(() => gigFromJson(project, created));
    if (missing.isEmpty) return gig;
    throw GigPartlySaved(withMissingMilestones(gig, missing));
  }

  /// Creates [milestones] on a new project in order. After one fails, the
  /// rest are kept to add later.
  Future<(List<_Json>, List<GigMilestone>)> _addMilestones(
    String projectId,
    List<GigMilestone> milestones,
  ) async {
    final id = Uri.encodeComponent(projectId);
    final created = <_Json>[];
    final missing = <GigMilestone>[];
    for (final (i, m) in milestones.indexed) {
      if (missing.isEmpty) {
        try {
          created.add(
            accountPayload(
              await _network.post<_Json>(
                '/project/create-milestone/$id/',
                data: {'name': m.name, 'due_date': _day(m.due), 'position': i},
              ),
            ),
          );
          continue;
        } on AccountFailure catch (error) {
          if (error.type == NetworkFailureType.unauthorized) rethrow;
        }
      }
      missing.add(m);
    }
    return (created, missing);
  }

  /// Creates the project, saves its plan as the web does, then adds the
  /// milestones the gig card reads.
  @override
  Future<WorkspaceRecord> create(String workspaceId, GigPlan plan) async {
    final ws = _ws(workspaceId);
    final project = accountPayload(
      await _network.post<_Json>(
        '/project/create-project/$ws/',
        data: newProjectJson(plan.project),
      ),
    );
    final projectId = _parse(() => project['id'] as String);
    var planSaved = true;
    try {
      accountPayload(
        await _network.put<_Json>(
          '/project/update-plan/${Uri.encodeComponent(projectId)}/',
          data: newPlanJson(plan.project, projectId),
        ),
      );
    } on AccountFailure catch (error) {
      if (error.type == NetworkFailureType.unauthorized) rethrow;
      planSaved = false;
    }
    final (created, missing) = await _addMilestones(projectId, plan.milestones);
    final gig = _parse(() => gigFromJson(project, created));
    if (planSaved && missing.isEmpty) return gig;
    throw GigPartlySaved(
      withMissingMilestones(gig, missing),
      planSaved: planSaved,
    );
  }

  @override
  Future<WorkspaceRecord> save(
    String workspaceId,
    WorkspaceRecord gig,
    GigEdit edit,
  ) async {
    _ws(workspaceId);
    final project = Uri.encodeComponent(gig.id);
    final before = gigMilestones(gig);
    final kept = {for (final m in edit.milestones) ?m.id};
    var failed = false;
    final missing = <GigMilestone>[];
    Future<void> attempt(Future<void> Function() write) async {
      try {
        await write();
      } on AccountFailure catch (error) {
        if (error.type == NetworkFailureType.unauthorized) rethrow;
        failed = true;
      }
    }

    final details = <String, Object?>{
      if (edit.name.trim() != gig.title) 'name': edit.name.trim(),
      if (edit.description.trim() != gig.notes)
        'description': edit.description.trim().isEmpty
            ? null
            : edit.description.trim(),
      if (edit.atRisk != (gig.fields['health'] == 'risk'))
        'health': edit.atRisk ? 'at_risk' : 'on_track',
    };
    if (details.isNotEmpty) {
      await attempt(
        () async => accountPayload(
          await _network.put<_Json>(
            '/project/update-project/$project/',
            data: details,
          ),
        ),
      );
    }
    for (final old in before) {
      if (old.id case final id? when !kept.contains(id)) {
        await attempt(
          () async => accountPayload(
            await _network.delete<_Json>(
              '/project/delete-milestone/$project/${Uri.encodeComponent(id)}/',
            ),
          ),
        );
      }
    }
    for (final (i, m) in edit.milestones.indexed) {
      final body = {
        'name': m.name.trim(),
        'due_date': _day(m.due),
        'position': i,
      };
      final id = m.id;
      if (id == null) {
        var added = false;
        await attempt(() async {
          accountPayload(
            await _network.post<_Json>(
              '/project/create-milestone/$project/',
              data: body,
            ),
          );
          added = true;
        });
        if (!added) missing.add(m);
        continue;
      }
      final old = before.where((b) => b.id == id).firstOrNull;
      final oldIndex = before.indexWhere((b) => b.id == id);
      if (old != null &&
          old.name == m.name.trim() &&
          _day(old.due) == _day(m.due) &&
          oldIndex == i) {
        continue;
      }
      await attempt(
        () async => accountPayload(
          await _network.put<_Json>(
            '/project/update-milestone/$project/${Uri.encodeComponent(id)}/',
            data: body,
          ),
        ),
      );
    }
    // One read of the project shows exactly what was saved.
    final detail = accountPayload(
      await _network.get<_Json>('/project/get-project/$project/'),
    );
    final saved = withMissingMilestones(
      _parse(
        () => gigFromJson(
          detail,
          (detail['milestones'] as List? ?? const []).cast<_Json>(),
        ),
      ),
      missing,
    );
    if (failed) throw GigPartlySaved(saved);
    return saved;
  }

  static String? _day(DateTime? d) => d?.toIso8601String().split('T').first;

  @override
  Future<WorkspaceRecord> toggleMilestone(
    String workspaceId,
    WorkspaceRecord gig,
    String milestone,
  ) async => throw const MilestoneFromTasks();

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

/// A project and its milestones as the gig the card shows. A milestone is
/// done once all its tasks are, which is how the server measures it.
WorkspaceRecord gigFromJson(
  Map<String, dynamic> p,
  List<Map<String, dynamic>> milestones,
) {
  final stats = p['stats'] as _Json? ?? const {};
  final next = p['next_milestone'] as _Json?;
  final ordered = [...milestones]
    ..sort(
      (a, b) =>
          (a['position'] as num? ?? 0).compareTo(b['position'] as num? ?? 0),
    );
  bool done(_Json m) =>
      (m['task_count'] as num? ?? 0) > 0 && (m['progress'] as num? ?? 0) >= 100;
  return WorkspaceRecord(
    id: p['id'] as String,
    section: WorkspaceSection.gigs,
    title: p['name'] as String,
    notes: p['description'] as String? ?? '',
    points: 0,
    status: WorkspaceStatus.inProgress,
    fields: {
      'health': switch (p['health']) {
        'at_risk' || 'off_track' => 'risk',
        _ => 'ontrack',
      },
      'mode': 'simple',
      'progress': '${(stats['progress'] as num? ?? 0).round()}',
      'accepted': '${(stats['first_time_right_rate'] as num? ?? 0).round()}',
      if (next?['name'] case final String name) 'next': name,
      for (final (i, m) in ordered.indexed) ...{
        if (m['due_date'] case final String due) 'm$i': due,
        if (m['id'] case final String id) 'mid$i': id,
      },
    },
    todos: {for (final m in ordered) m['name'] as String: done(m)},
  );
}
