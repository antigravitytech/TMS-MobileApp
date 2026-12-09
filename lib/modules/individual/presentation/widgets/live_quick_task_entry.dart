import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/network_failure_localization.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../tasks/domain/task.dart';
import '../../application/individual_home.dart';
import 'individual_home_widgets.dart';

class LiveQuickTaskEntry extends ConsumerWidget {
  const LiveQuickTaskEntry({
    super.key,
    required this.workspaceId,
    required this.onCreated,
  });

  final String workspaceId;
  final ValueChanged<TaskItem> onCreated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = individualHomeProvider(workspaceId);
    final line = ref.watch(provider);
    final actions = ref.read(provider.notifier);
    return IndividualQuickAdd(
      line: line,
      onChanged: actions.edit,
      onAdd: () async {
        try {
          final task = await actions.addLive();
          if (task == null || !context.mounted) return;
          onCreated(task);
          designToast(
            context,
            context.tr(
              'individual.task_added',
              namedArgs: {'title': task.title},
            ),
          );
        } on Exception catch (error) {
          if (!context.mounted) return;
          final message = switch (error) {
            QuickTaskTargetUnavailable(:final token) => context.tr(
              'individual.task_target_unavailable',
              namedArgs: {'name': token},
            ),
            AccountFailure(:final type) => type.localizedMessage(context),
            _ => context.tr('workspaces.try_again'),
          };
          designToast(context, message);
        }
      },
    );
  }
}
