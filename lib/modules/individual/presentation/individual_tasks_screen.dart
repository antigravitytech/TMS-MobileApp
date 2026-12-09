import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../tasks/presentation/tasks_screen.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import 'widgets/live_individual_quick_add.dart';

class IndividualTasksScreen extends ConsumerWidget {
  const IndividualTasksScreen({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(environmentProvider).isLive) return const TasksScreen();
    return TasksScreen(
      navigation: const WorkspaceNavigation(
        kind: WorkspaceKind.individual,
        active: TmsRoute.more,
      ),
      createButton: LiveIndividualQuickAdd(workspaceId: workspaceId),
    );
  }
}
