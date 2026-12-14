import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../../admin/presentation/widgets/invite_sheet.dart';
import '../../../authentication/application/account_session.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../specials/presentation/widgets/special_compose.dart';
import '../../../../shared/widgets/tms_date_box.dart';
import '../../../specials/presentation/widgets/special_schedule_form.dart';
import '../../application/club_controller.dart';
import '../../application/club_space.dart';

part 'club_fee_form.dart';
part 'club_attendance_form.dart';
part 'club_notice_composer.dart';

/// Opens the create sheet for [tab], as the web's add dialogs: a session,
/// a member fee, someone on the attendance list or a notice.
Future<void> showClubAdd(
  BuildContext context,
  String workspaceId,
  ClubTab tab,
) => designSheet<void>(
  context,
  title: context.tr(switch (tab) {
    ClubTab.fees => 'club.form.fee_title',
    ClubTab.attendance => 'club.form.attendee_title',
    ClubTab.notices => 'workspace_quick_add.post_notice',
    _ => 'workspace_quick_add.add_session',
  }),
  builder: (sheet) => switch (tab) {
    ClubTab.fees => _ClubFeeForm(workspaceId: workspaceId),
    ClubTab.attendance => _ClubAttendanceForm(workspaceId: workspaceId),
    ClubTab.notices => ClubNoticeComposer(
      workspaceId: workspaceId,
      onPosted: () {
        if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
      },
    ),
    _ => _ClubSessionForm(workspaceId: workspaceId),
  },
);

String clubError(BuildContext context, Object error) => switch (error) {
  ClubSessionInputError.title => context.tr('club.live.title_required'),
  ClubSessionInputError.date => context.tr('club.live.date_required'),
  ClubFeeInputError.member => context.tr('club.form.member_required'),
  ClubFeeInputError.amount => context.tr('club.live.fee_amount_required'),
  ClubFeeInputError.paid => context.tr('club.form.paid_invalid'),
  ClubFeeInputError.balanceChanged => context.tr(
    'club.live.payment_check_balance',
  ),
  ClubNoticeInputError.text => context.tr('club.live.notice_required'),
  ClubAttendanceInputError.name => context.tr('club.live.member_name_required'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};

/// The space's load failure, with a retry, at the top of a sheet or tab.
Widget clubLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  spacing: DesignSpace.item,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(clubError(context, error)),
    TmsButton(
      label: context.tr('workspaces.try_again'),
      outlined: true,
      onPressed: retry,
    ),
  ],
);

/// A save failure other than a field's own, just above the button.
Widget _formError(BuildContext context, Object error) => Semantics(
  liveRegion: true,
  child: Text(
    clubError(context, error),
    style: const TextStyle(color: DesignColor.red),
  ),
);

/// The shared schedule form, writing a club session.
class _ClubSessionForm extends ConsumerWidget {
  const _ClubSessionForm({required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = clubSpaceProvider(workspaceId);
    final space = ref.watch(provider);
    return SpecialScheduleForm(
      copy: 'club.schedule',
      titleError: ClubSessionInputError.title,
      errorMessage: clubError,
      busy: space.value?.saving == true,
      ready: space.hasValue && !space.isLoading,
      loadFeedback: switch (space.error) {
        final error? => clubLoadFeedback(
          context,
          error,
          () => ref.invalidate(provider),
        ),
        null => null,
      },
      onSave: ref.read(provider.notifier).add,
    );
  }
}
