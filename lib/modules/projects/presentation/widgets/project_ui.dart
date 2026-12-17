/// What the project screens share: wording, colours, saving with Undo, and
/// the small pieces their cards are made of. It also brings in what nearly
/// every one of them needs.
library;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_response.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_bottom_sheet.dart';
import '../../../authentication/domain/account.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/project_detail_controller.dart';
import '../../domain/plan_editor.dart';

export 'package:easy_localization/easy_localization.dart'
    hide TextDirection, MapExtension;
export 'package:flutter_riverpod/flutter_riverpod.dart';
// The plan has a Baseline of its own.
export 'package:material_ui/material_ui.dart' hide Baseline;

export '../../../../shared/design/design_tokens.dart';
export '../../../../shared/design/design_widgets.dart';
export '../../../../shared/design/tms_icons.dart';
export '../../../../shared/kit/kit.dart';
export '../../../../shared/kit/kit_controls.dart' show KitSegment;
export '../../../../shared/widgets/tms_button.dart';
export '../../../../shared/widgets/tms_chip.dart';
export '../../../../shared/widgets/tms_confirm_dialog.dart';
export '../../../../shared/widgets/tms_form_section.dart';
export '../../../../shared/widgets/tms_text_field.dart';
export '../../application/project_detail_controller.dart';
export '../../domain/plan_editor.dart';
export '../../domain/plan_schedule.dart';
export '../../domain/project_detail.dart';
export '../../domain/project_plan.dart';
export '../../domain/project_roles.dart';
export '../../domain/work_calendar.dart';
export 'project_pieces.dart';
export 'project_words.dart';

/// What went wrong with a change, for a toast or an inline message. The
/// server's own words win, since they say which rule stopped it.
String projectErrorText(BuildContext context, Object error) => switch (error) {
  PlanNotAllowed() => context.tr('project.not_your_role'),
  AccountFailure(type: NetworkFailureType.conflict, :final detail) =>
    detail == null || detail.isEmpty
        ? context.tr('project.conflict')
        : context.tr('project.conflict_why', namedArgs: {'why': detail}),
  AccountFailure(type: NetworkFailureType.forbidden, :final detail?)
      when detail.isNotEmpty =>
    detail,
  _ => taskErrorMessage(context, error),
};

void projectError(BuildContext context, Object error) =>
    designToast(context, projectErrorText(context, error));

/// Says [text]. With [back] it offers Undo for ten seconds.
void projectSaved(BuildContext context, String text, [UndoPlan? back]) =>
    designToast(
      context,
      text,
      duration: back == null ? null : const Duration(seconds: 10),
      action: back == null ? null : context.tr('project.undo'),
      onAction: back == null
          ? null
          : () async {
              try {
                await back();
              } on Object catch (error) {
                if (context.mounted) projectError(context, error);
              }
            },
    );

/// Saves a change to the plan and says [done]. With [undo] the message
/// offers to take it back for ten seconds. False when it wasn't saved.
Future<bool> saveProject(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  void Function(PlanEditor edit) change, {
  String? done,
  bool undo = false,
}) async {
  try {
    final back = await ref
        .read(projectDetailProvider(projectId).notifier)
        .edit(change);
    if (context.mounted && done != null) {
      projectSaved(context, done, undo ? back : null);
    }
    return true;
  } on Object catch (error) {
    if (context.mounted) projectError(context, error);
    return false;
  }
}

/// Runs a change that isn't an edit to the plan, such as a review action.
Future<bool> runProject(
  BuildContext context,
  Future<void> Function() change, {
  String? done,
}) async {
  try {
    await change();
    if (context.mounted && done != null) designToast(context, done);
    return true;
  } on Object catch (error) {
    if (context.mounted) projectError(context, error);
    return false;
  }
}

/// A sheet that stays open while things change in it. It has messages of
/// its own, since the page's would show behind it.
Future<T?> showProjectSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showTmsBottomSheet<T>(
  context: context,
  expand: true,
  showDragHandle: true,
  radius: 30,
  builder: (_) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: Builder(
        builder: (sheet) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            DesignSpace.page,
            0,
            DesignSpace.page,
            DesignSpace.section + MediaQuery.viewPaddingOf(sheet).bottom,
          ),
          child: builder(sheet),
        ),
      ),
    ),
  ),
);
