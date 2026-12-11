import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

/// A project and its milestones as the gig the card shows. A milestone is
/// done once all its tasks are, which is how the server measures it.
WorkspaceRecord gigFromJson(
  Map<String, dynamic> p,
  List<Map<String, dynamic>> milestones,
) {
  final stats = p['stats'] as Map<String, dynamic>? ?? const {};
  final next = p['next_milestone'] as Map<String, dynamic>?;
  final ordered = [...milestones]
    ..sort(
      (a, b) =>
          (a['position'] as num? ?? 0).compareTo(b['position'] as num? ?? 0),
    );
  bool done(Map<String, dynamic> m) =>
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
      if (next?['due_date'] case final String due) 'nextDue': due,
      'open': '${(stats['open_tasks'] as num? ?? 0).round()}',
      'overdue': '${(stats['overdue_tasks'] as num? ?? 0).round()}',
      for (final (i, m) in ordered.indexed) ...{
        if (m['due_date'] case final String due) 'm$i': due,
        if (m['id'] case final String id) 'mid$i': id,
      },
    },
    todos: {for (final m in ordered) m['name'] as String: done(m)},
  );
}
