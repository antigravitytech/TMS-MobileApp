import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_response.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../authentication/domain/account.dart';
import '../../application/task_checklist_controller.dart';
import '../tasks_screen.dart' show taskErrorMessage;

/// Whether [error] means the task is confidential and hidden from me.
bool isTaskLocked(Object error) =>
    error is AccountFailure && error.type == NetworkFailureType.forbidden;

/// The web's locked task: it's confidential, and the people on it can be
/// asked for access.
Future<void> showTaskLockedSheet(
  BuildContext context,
  WidgetRef ref,
  String taskId,
) => designSheet<void>(
  context,
  title: context.tr('tasks.locked.title'),
  builder: (sheet) => _LockedBody(taskId: taskId),
);

class _LockedBody extends ConsumerStatefulWidget {
  const _LockedBody({required this.taskId});
  final String taskId;

  @override
  ConsumerState<_LockedBody> createState() => _LockedBodyState();
}

class _LockedBodyState extends ConsumerState<_LockedBody> {
  bool sending = false, sent = false;

  Future<void> _request() async {
    setState(() => sending = true);
    try {
      await ref.read(requestTaskAccessProvider)(widget.taskId);
      if (mounted) setState(() => sent = true);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      Row(
        spacing: DesignSpace.item,
        children: [
          const Icon(TmsIcons.lock, color: DesignColor.amber),
          Expanded(
            child: Text(
              context.tr('tasks.locked.body'),
              style: TextStyle(color: context.muted),
            ),
          ),
        ],
      ),
      TmsButton(
        label: context.tr(sent ? 'tasks.locked.sent' : 'tasks.locked.request'),
        busy: sending,
        onPressed: sent ? null : _request,
      ),
    ],
  );
}
