import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/domain/task.dart';

/// Asks before approving [task], as the web does, with an optional closing
/// comment. Returns the comment, or null when the reviewer backed out.
Future<String?> confirmApproval(BuildContext context, TaskItem task) {
  final name = task.assignee?.firstName.trim() ?? '';
  return designSheet<String>(
    context,
    title: context.tr(
      name.isEmpty
          ? 'approvals.approve_title_plain'
          : 'approvals.approve_title',
      namedArgs: {'name': name},
    ),
    builder: (sheet) => _ApproveForm(task: task),
  );
}

class _ApproveForm extends StatefulWidget {
  const _ApproveForm({required this.task});
  final TaskItem task;
  @override
  State<_ApproveForm> createState() => _ApproveFormState();
}

class _ApproveFormState extends State<_ApproveForm> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      DesignLabel(widget.task.title),
      TmsTextField(
        label: context.tr('approvals.closing_comment'),
        hint: context.tr('approvals.closing_comment_hint'),
        controller: _comment,
        maxLines: 3,
      ),
      TmsButton(
        label: context.tr('common.approve'),
        onPressed: () => Navigator.pop(context, _comment.text.trim()),
      ),
    ],
  );
}
