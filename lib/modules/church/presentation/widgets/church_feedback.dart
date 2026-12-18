import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../application/church_services.dart';

/// The message for a failed Church write or load.
String churchErrorText(BuildContext context, Object error) => switch (error) {
  ChurchInputError.title => context.tr('church.live.title_required'),
  ChurchInputError.time => context.tr('church.live.time_invalid'),
  ChurchInputError.role => context.tr('church.live.role_required'),
  ChurchInputError.person => context.tr('church.live.person_required'),
  ChurchInputError.count => context.tr('church.live.count_invalid'),
  ChurchInputError.changed => context.tr('church.live.changed'),
  ChurchInputError.amount => context.tr('church.live.amount_invalid'),
  ChurchInputError.fund => context.tr('church.live.fund_required'),
  ChurchInputError.builtinFund => context.tr('church.live.builtin_fund'),
  ChurchInputError.pledger => context.tr('church.live.pledger_required'),
  ChurchInputError.text => context.tr('church.live.text_required'),
  ChurchInputError.name => context.tr('church.live.name_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};

/// A failed load, with a retry button.
class ChurchLoadFeedback extends StatelessWidget {
  const ChurchLoadFeedback({
    super.key,
    required this.error,
    required this.retry,
  });
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      DesignLabel(churchErrorText(context, error)),
      DesignButton(
        context.tr('workspaces.try_again'),
        secondary: true,
        onPressed: retry,
      ),
    ],
  );
}

/// An inline form error, read out when it appears.
class ChurchFormError extends StatelessWidget {
  const ChurchFormError(this.error, {super.key});
  final Object error;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DesignLabel(churchErrorText(context, error)),
  );
}

/// Confirms removing [title], then runs [action] and toasts any failure.
Future<void> confirmChurchRemove(
  BuildContext context,
  String title,
  Future<void> Function() action,
) async {
  final confirmed = await showTmsConfirmDialog(
    context,
    title: context.tr('workspaces.remove'),
    message: context.tr(
      'workspaces.remove_prompt',
      namedArgs: {'title': title},
    ),
    confirmLabel: context.tr('workspaces.remove'),
    icon: TmsIcons.delete,
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  await runChurchAction(context, action);
}

/// Runs [action] and toasts the error when it fails. Returns whether it
/// succeeded.
Future<bool> runChurchAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on Exception catch (error) {
    if (context.mounted) designToast(context, churchErrorText(context, error));
    return false;
  }
}

/// Active members for the pickers, from the live member list.
List<TmsMember> churchPickerMembers(WidgetRef ref, String workspaceId) => [
  for (final m
      in ref.watch(churchMembersProvider(workspaceId)).value ??
          const <({String id, String name})>[])
    (id: m.id, name: m.name, detail: '', photo: null),
];

/// A date field that opens the date picker.
class ChurchDateBox extends StatelessWidget {
  const ChurchDateBox({
    super.key,
    required this.date,
    required this.onChanged,
    this.placeholder,
    this.enabled = true,
  });

  /// The picked day; [placeholder] shows while it is null.
  final DateTime? date;
  final ValueChanged<DateTime> onChanged;
  final String? placeholder;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TmsPickerBox(
    icon: TmsIcons.calendar,
    text: switch (date) {
      final day? => DateFormat.yMMMEd(context.locale.toString()).format(day),
      null => placeholder ?? '',
    },
    onTap: () async {
      if (!enabled) return;
      final picked = await showDatePicker(
        context: context,
        switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
        switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
        initialDate: date ?? DateUtils.dateOnly(DateTime.now()),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (picked != null) onChanged(picked);
    },
  );
}

/// A Church sheet form: shows the error inline, disables while saving and
/// closes once [submit]'s action succeeds.
abstract class ChurchFormState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  String get workspaceId;
  Object? error;

  bool get busy =>
      ref.watch(churchServicesProvider(workspaceId)).value?.saving == true;
  ChurchSpace get space =>
      ref.read(churchServicesProvider(workspaceId).notifier);

  Future<void> submit(Future<void> Function() action, [String? done]) async {
    FocusScope.of(context).unfocus();
    setState(() => error = null);
    try {
      await action();
      if (!mounted) return;
      if (done != null) designToast(context, context.tr(done));
      Navigator.pop(context);
    } on Exception catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Widget form(List<Widget> fields, String action, VoidCallback onSave) =>
      Column(
        spacing: DesignSpace.field,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?switch (error) {
            final e? => ChurchFormError(e),
            null => null,
          },
          ...fields,
          TmsButton(
            label: context.tr(action),
            busy: busy,
            onPressed: busy ? null : onSave,
          ),
        ],
      );
}
