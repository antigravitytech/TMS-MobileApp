import '../../chores/data/chores_repository.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../school/data/school_items.dart';
import '../../school/data/school_repository.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

enum FamilyHomeRole { child, parent }

FamilyHomeRole? familyHomeRole(LiveHomeData data) {
  if (data.workspace.kind != 'family' ||
      data.workspace.approval != 'approved' ||
      data.failed.contains('context')) {
    return null;
  }
  return switch (data.object('context')['role']) {
    'member' => FamilyHomeRole.child,
    'owner' || 'admin' => FamilyHomeRole.parent,
    _ => null,
  };
}

/// Data visible on the signed-in child's home. Null sections can be retried.
class KidHomeData {
  KidHomeData.fromDashboard(
    LiveHomeData data,
    LocalWorkspace? space,
    String userId,
  ) : chores = _read(
        data,
        'space',
        () => familyChoresFromSpace(
          data.workspace,
          data.object('space'),
        ).where((row) => row.fields['member'] == userId).toList(),
      ),
      school = _read(
        data,
        'school',
        () => [
          for (final row in data.rows('school'))
            if (schoolItemChildId(row) == userId) schoolItemFromJson(row),
        ],
      ),
      points = _read(
        data,
        'family',
        () => _points(data.object('family'), userId),
      ),
      rewards = _read(data, 'family', () {
        if (data.object('family')['rewards'] is! List) {
          throw const FormatException();
        }
        return (space?.items(WorkspaceSection.rewards) ??
                const <WorkspaceRecord>[])
            .toList()
          ..sort((a, b) => a.points.compareTo(b.points));
      });

  final List<WorkspaceRecord>? chores, rewards;
  final List<SchoolItem>? school;
  final int? points;

  bool get hasUnavailableSection =>
      chores == null || school == null || points == null || rewards == null;

  int get choresLeft =>
      chores?.where((row) => row.status != WorkspaceStatus.done).length ?? 0;

  WorkspaceRecord? get nextReward {
    final balance = points;
    if (balance == null) return null;
    return rewards?.where((reward) => reward.points > balance).firstOrNull;
  }

  static int _points(DashboardJson family, String userId) {
    final balances = (family['points'] as List).cast<DashboardJson>();
    final balance = balances
        .where((row) => row['user_id'] == userId)
        .firstOrNull;
    return balance == null ? 0 : (balance['points'] as num).toInt();
  }

  static T? _read<T>(LiveHomeData data, String section, T Function() read) {
    if (data.failed.contains(section)) return null;
    try {
      return read();
    } on TypeError {
      return null;
    } on FormatException {
      return null;
    }
  }
}
