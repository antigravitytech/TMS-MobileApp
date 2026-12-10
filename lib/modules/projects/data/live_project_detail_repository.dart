import 'dart:convert';

import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/project.dart';
import '../domain/project_controls.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/project_rules.dart';
import 'project_detail_repository.dart';

part 'live_plan_controls.dart';
part 'live_project_reviews.dart';

typedef _Json = Map<String, dynamic>;

/// A project over `get-project` and its plan over `get-plan` and
/// `update-plan`. The plan is saved whole, so the last plan read is kept and
/// only the fields this app changes are written back into it.
class LiveProjectDetailRepository implements ProjectDetailRepository {
  LiveProjectDetailRepository(
    this._network, {
    required this.me,
    this.workspace,
  });

  final NetworkCallsRepository _network;
  final String me;

  /// The workspace whose plans [reviews] reads.
  final AccountWorkspace? workspace;
  final _raw = <String, _Json>{};
  final _projects = <String, _Json>{};

  static final _day = DateFormat('yyyy-MM-dd');

  Future<T> _get<T>(String path) async =>
      accountPayload(await _network.get<T>(path));

  static String _name(_Json? user) => user == null
      ? ''
      : '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim();

  @override
  Future<List<ProjectReview>> reviews() async {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return _liveReviews(_network, Uri.encodeComponent(id), me);
  }

  @override
  Future<ProjectDetail> load(String projectId) async {
    final id = Uri.encodeComponent(projectId);
    final project = await _get<_Json>('/project/get-project/$id/');
    final plan = await _get<_Json>('/project/get-plan/$id/');
    _projects[projectId] = project;
    return _remember(projectId, plan);
  }

  ProjectDetail _remember(String projectId, _Json plan) {
    // A deep copy, so later edits never touch what the server sent.
    _raw[projectId] = jsonDecode(jsonEncode(plan)) as _Json;
    return _parse(() => detailFromJson(_projects[projectId]!, plan, me: me));
  }

  /// A project and its plan, as the API returns them, for [me].
  static ProjectDetail detailFromJson(
    Map<String, dynamic> project,
    Map<String, dynamic> plan, {
    required String me,
  }) {
    final owner = project['owner'] as _Json?;
    final alternate = project['alternate_owner'] as _Json?;
    final people = <String, String>{
      for (final m in (project['members'] as List? ?? const []).cast<_Json>())
        (m['user'] as _Json)['id'] as String: _name(m['user'] as _Json),
      if (owner != null) owner['id'] as String: _name(owner),
      if (alternate != null) alternate['id'] as String: _name(alternate),
    };
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    List<PlanNote> notes(Object? list, String key) => [
      for (final e in (list as List? ?? const []).cast<_Json>())
        (at: date(e['at']) ?? DateTime(2000), text: '${e[key] ?? ''}'),
    ];
    final closeout = plan['closeout'] as _Json?;
    return ProjectDetail(
      id: project['id'] as String,
      name: project['name'] as String? ?? '',
      health: ProjectHealth.parse(project['health'] as String? ?? ''),
      me: me,
      people: people,
      version: (plan['version'] as num).toInt(),
      mode: plan['mode'] as String? ?? 'Simple',
      outcome: plan['outcome'] as String? ?? '',
      brief: plan['brief'] as String? ?? '',
      acceptOwner: plan['accept_owner'] as String? ?? '',
      start: date(plan['start']),
      closed: plan['closed'] == true,
      closedAt: date(plan['closed_at']),
      migrated: plan['migrated'] == true,
      lesson: closeout?['lesson'] as String? ?? '',
      canManage:
          owner?['id'] == me ||
          alternate?['id'] == me ||
          (project['members'] as List? ?? const []).cast<_Json>().any(
            (m) =>
                (m['user'] as _Json?)?['id'] == me &&
                m['role'] == 'project_manager',
          ),
      deliverables: [
        for (final d
            in (plan['deliverables'] as List? ?? const []).cast<_Json>())
          Deliverable(
            id: d['id'] as String,
            name: d['name'] as String? ?? '',
            owner: d['owner'] as String? ?? '',
            reviewer: d['reviewer'] as String? ?? '',
            accept: d['accept'] as String? ?? '',
            state: DeliverableState.parse(d['state'] as String?),
            version: (d['version'] as num?)?.toInt() ?? 1,
            acceptedVersion: (d['accepted_version'] as num?)?.toInt(),
            acceptedBy: d['accepted_by'] as String?,
            returnReason: d['return_reason'] as String? ?? '',
            due: date(d['due']),
            evidence: notes(d['evidence'], 'name'),
            history: notes(d['history'], 'text'),
            budget: (d['budget'] as num?)?.toDouble(),
            submittedBy: d['submitted_by'] as String?,
            submittedAt: date(d['submitted_at']),
          ),
      ],
      tasks: [
        for (final t in (plan['tasks'] as List? ?? const []).cast<_Json>())
          PlanTask(
            id: t['id'] as String,
            title: t['title'] as String? ?? '',
            deliverable: t['deliverable'] as String? ?? '',
            owner: t['owner'] as String? ?? '',
            start: date(t['start']) ?? DateTime.now(),
            duration: (t['duration'] as num?)?.toInt() ?? 1,
            state: PlanTaskState.values.byName(t['state'] as String? ?? 'todo'),
            effort: (t['effort'] as num?)?.toDouble(),
            deps: [
              for (final d in (t['deps'] as List? ?? const []).cast<_Json>())
                d['id'] as String,
            ],
            blocker: (t['blocker'] as _Json?)?['help'] as String? ?? '',
            taskId: t['task_id'] as String?,
          ),
      ],
      milestones: [
        for (final m in (plan['milestones'] as List? ?? const []).cast<_Json>())
          PlanMilestone(
            id: m['id'] as String,
            name: m['name'] as String? ?? '',
            date: date(m['date']),
            deliverables: [
              for (final d in m['deliverables'] as List? ?? const []) '$d',
            ],
          ),
      ],
      activity: [
        for (final a in (plan['activity'] as List? ?? const []).cast<_Json>())
          (
            at: date(a['at']) ?? DateTime(2000),
            who: a['who'] as String? ?? '',
            text: a['text'] as String? ?? '',
          ),
      ],
      controls: _readControls(plan),
    );
  }

  @override
  Future<ProjectDetail> save(ProjectDetail previous, ProjectDetail next) async {
    final raw = _raw[next.id];
    if (raw == null) throw const AccountFailure(NetworkFailureType.conflict);
    final plan = jsonDecode(jsonEncode(raw)) as _Json;
    _write(plan, previous, next);
    final response = accountPayload(
      await _network.put<Object>(
        '/project/update-plan/${Uri.encodeComponent(next.id)}/',
        data: {'base_version': previous.version, 'plan': plan},
      ),
    );
    if (response is Map && response['version'] != null) {
      return _remember(next.id, response.cast<String, dynamic>());
    }
    return load(next.id);
  }

  @override
  Future<ProjectDetail> act(
    ProjectDetail current,
    Deliverable d,
    DeliverableAction action, {
    String text = '',
  }) async {
    final response = accountPayload(
      await _network.post<Object>(
        '/project/deliverable-action/${Uri.encodeComponent(current.id)}/'
        '${Uri.encodeComponent(d.id)}/',
        data: {
          'base_version': current.version,
          'action': action.code,
          if (action == DeliverableAction.giveBack) 'reason': text.trim(),
          if (action == DeliverableAction.evidence) 'name': text.trim(),
        },
      ),
    );
    if (response is Map && response['version'] != null) {
      return _remember(current.id, response.cast<String, dynamic>());
    }
    return load(current.id);
  }

  /// Writes what this app edits into [plan], leaving everything else.
  void _write(_Json plan, ProjectDetail before, ProjectDetail p) {
    String day(DateTime d) => _day.format(d);
    final rawDeliverables = (plan['deliverables'] as List? ?? []).cast<_Json>();
    plan['deliverables'] = [
      for (final d in p.deliverables)
        {
          ...rawDeliverables.firstWhere(
            (r) => r['id'] == d.id,
            orElse: () => {
              'id': d.id,
              'name': d.name,
              'owner': d.owner,
              'reviewer': d.reviewer,
              'accept': d.accept.isEmpty ? null : d.accept,
              'weight': 1,
              'required': true,
              'budget': null,
            },
          ),
          'state': d.state.code,
          'version': d.version,
          'accepted_version': d.acceptedVersion,
          'accepted_by': d.acceptedBy,
          if (d.state == DeliverableState.accepted &&
              !rawDeliverables.any(
                (r) => r['id'] == d.id && r['state'] == 'accepted',
              ))
            'accepted_at': day(DateTime.now()),
          if (d.state == DeliverableState.submitted) ...{
            'submitted_by': d.submittedBy ?? me,
            'submitted_at': day(d.submittedAt ?? DateTime.now()),
          },
          'return_reason': d.returnReason.isEmpty ? null : d.returnReason,
          'evidence': [
            for (final e in d.evidence) {'name': e.text, 'at': day(e.at)},
          ],
          'history': [
            for (final h in d.history) {'at': day(h.at), 'text': h.text},
          ],
        },
    ];
    final tasks = (plan['tasks'] as List? ?? []).cast<_Json>();
    plan['tasks'] = [
      for (final r in tasks)
        if (p.tasks.where((t) => t.id == r['id']).firstOrNull case final t?)
          {
            ...r,
            'start': day(t.start),
            'duration': t.duration,
            'state': t.state.name,
          }
        else
          r,
      for (final t in p.tasks)
        if (!tasks.any((r) => r['id'] == t.id))
          {
            'id': t.id,
            'title': t.title,
            'deliverable': t.deliverable,
            'owner': t.owner,
            'duration': t.duration,
            'effort': t.duration * 4,
            'start': day(t.start),
            'state': t.state.name,
            'deps': <Object>[],
            'checklist': <Object>[],
            'comments': <Object>[],
            'history': <Object>[],
          },
    ];
    final milestones = (plan['milestones'] as List? ?? []).cast<_Json>();
    plan['milestones'] = [
      ...milestones,
      for (final m in p.milestones)
        if (!milestones.any((r) => r['id'] == m.id))
          {
            'id': m.id,
            'name': m.name,
            'date': m.date == null ? null : day(m.date!),
            'deliverables': m.deliverables,
          },
    ];
    plan['activity'] = [
      for (final a in p.activity)
        {'at': a.at.toUtc().toIso8601String(), 'who': a.who, 'text': a.text},
    ];
    plan['mode'] = p.mode;
    _writeControls(plan, before, p);
    plan['closed'] = p.closed;
    plan['closed_at'] = p.closedAt == null ? null : day(p.closedAt!);
    if (p.closed && p.lesson.isNotEmpty) {
      plan['closeout'] = {
        'lesson': p.lesson,
        'followup': '',
        'exception': null,
      };
    }
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on ArgumentError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
