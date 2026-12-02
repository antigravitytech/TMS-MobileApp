import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../chores/application/chores_controller.dart';
import '../../home/application/live_home.dart';
import '../../school/application/school_controller.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/workspace_kind.dart';

/// Open chores and school work awaiting a parent's check, for the family
/// tab bar. The counts follow the boards, which realtime events refresh.
final familyNavBadgesProvider =
    Provider.autoDispose<Map<WorkspaceSection, int>>((ref) {
      final id = ref.watch(environmentProvider).isLive
          ? ref.watch(activeLiveWorkspaceProvider)?.id
          : ref.watch(localWorkspacesProvider).value?.active?.id;
      if (id == null) return const {};
      final chores = ref.watch(choresBoardProvider(id)).value?.chores ?? [];
      return {
        WorkspaceSection.chores: chores
            .where((chore) => chore.status != WorkspaceStatus.done)
            .length,
        WorkspaceSection.school: ref
            .watch(schoolControllerProvider(id))
            .pendingChecks,
      };
    });
