import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/chores_board.dart';

part 'live_chores_repository.dart';
part 'mock_chores_repository.dart';

final choresRepositoryProvider = Provider<ChoresRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveChoresRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockChoresRepository(
    ref.read(localWorkspacesProvider.notifier),
    () async =>
        ref.read(localWorkspacesProvider).value ??
        await ref.read(localWorkspacesProvider.future),
  );
});

/// A new chore, due on the day [due], with an optional [note].
typedef NewChore = ({
  String title,
  ChorePerson who,
  DateTime due,
  int points,
  String note,
});

abstract interface class ChoresRepository {
  Future<ChoresBoard> load(String workspaceId);

  /// Adds a chore and returns the updated chores.
  Future<List<WorkspaceRecord>> add(String workspaceId, NewChore chore);

  /// Moves a chore between to do, in progress and done.
  Future<List<WorkspaceRecord>> setStatus(
    String workspaceId,
    WorkspaceRecord chore,
    WorkspaceStatus status,
  );

  /// Awards [points] to an app user and returns everyone's points by name.
  Future<Map<String, int>> award(
    String workspaceId,
    ChorePerson person,
    int points,
  );

  /// Whether finishing a chore awards its points by itself (the preview
  /// counts done chores), or the app must award them.
  bool get pointsFromStatus;
}

/// The due date a due code (`today`, `tomorrow` or `week`) means, from
/// [today].
DateTime choreDueDate(String due, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  return switch (due) {
    'tomorrow' => day.add(const Duration(days: 1)),
    'week' => day.add(Duration(days: 7 - day.weekday)),
    _ => day,
  };
}

/// The due code for a date, if it's today, tomorrow or later this week.
String? choreDueKey(DateTime? due, DateTime today) {
  if (due == null) return null;
  final day = DateTime(today.year, today.month, today.day);
  final days = DateTime(due.year, due.month, due.day).difference(day).inDays;
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days > 1 && days <= 7 - day.weekday) return 'week';
  return null;
}
