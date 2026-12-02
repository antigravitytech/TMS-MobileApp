import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_space_projection.dart';
import '../domain/workspace_kind.dart';
import 'local_workspaces.dart';

/// The kind of the workspace in use, live or local; null while unknown.
final activeWorkspaceKindProvider = Provider<WorkspaceKind?>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    final live = ref.watch(activeLiveWorkspaceProvider);
    return live == null ? null : liveWorkspaceShell(live)?.kind;
  }
  return ref.watch(localWorkspacesProvider).value?.active?.kind;
});
