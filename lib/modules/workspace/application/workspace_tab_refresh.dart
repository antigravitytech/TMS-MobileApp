import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../chores/application/chores_board.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/application/gigs_controller.dart';
import '../../individual/application/individual_space.dart';
import '../../school/application/school_controller.dart';
import '../domain/workspace_kind.dart';
import 'local_workspaces.dart';

final refreshWorkspaceTabProvider = Provider<void Function(WorkspaceSection)>(
  (ref) =>
      (section) => _refreshWorkspaceTab(ref, section),
);

void _refreshWorkspaceTab(Ref ref, WorkspaceSection section) {
  final live = ref.read(environmentProvider).isLive;
  final active = live ? ref.read(activeLiveWorkspaceProvider) : null;
  final workspace = live
      ? (active == null ? null : liveWorkspaceShell(active))
      : ref.read(localWorkspacesProvider).value?.active;
  if (workspace == null || !workspace.kind.sections.contains(section)) return;
  if (live &&
      liveWorkspaceSections[workspace.kind]?.contains(section) != true) {
    return;
  }
  final id = workspace.id;
  switch (section) {
    case WorkspaceSection.gigs:
      final provider = gigsProvider(id);
      if (!ref.read(provider).isLoading) ref.invalidate(provider);
    case WorkspaceSection.time || WorkspaceSection.invoices:
      final provider = individualSpaceProvider(id);
      if (!ref.read(provider).isLoading) ref.invalidate(provider);
    case WorkspaceSection.chores:
      final provider = choresBoardProvider(id);
      if (!ref.read(provider).isLoading) ref.invalidate(provider);
    case WorkspaceSection.school:
      ref.read(schoolControllerProvider(id)).load();
    default:
      break;
  }
}
