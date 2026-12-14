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
import '../../../polls/presentation/new_poll_sheet.dart';
import '../../../specials/domain/special_schedule_draft.dart';
import '../../../../shared/widgets/tms_date_box.dart';
import '../../../specials/presentation/widgets/special_schedule_form.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/committee_board.dart';
import '../../data/committee_repository.dart';

part 'committee_record_forms.dart';

/// Opens the create sheet for [section], as the web's add dialogs: a
/// meeting, an action item, the minutes, or a question to vote on (the
/// shared new poll sheet, as Decisions are polls on the web).
Future<void> showCommitteeAdd(
  BuildContext context,
  String workspaceId,
  WorkspaceSection section,
) {
  if (section == WorkspaceSection.decisions) {
    return showNewPollSheet(context, workspaceId);
  }
  return designSheet<void>(
    context,
    title: context.tr(switch (section) {
      WorkspaceSection.meetings => 'workspace_quick_add.schedule_meeting',
      WorkspaceSection.minutes => 'workspace_quick_add.take_minutes',
      _ => 'committee.live.add_action',
    }),
    builder: (_) => switch (section) {
      WorkspaceSection.meetings => _MeetingForm(workspaceId: workspaceId),
      WorkspaceSection.minutes => _MinutesForm(workspaceId: workspaceId),
      _ => _ActionForm(workspaceId: workspaceId),
    },
  );
}

String committeeSaveError(BuildContext context, Object error) =>
    switch (error) {
      CommitteeInputError.title => context.tr('committee.live.title_required'),
      CommitteeInputError.date => context.tr('committee.live.date_required'),
      CommitteeInputError.minutes => context.tr(
        'committee.live.minutes_required',
      ),
      AccountFailure() => accountErrorMessage(context, error),
      _ => context.tr('workspaces.try_again'),
    };

/// The board's load failure, with a retry, at the top of a sheet or tab.
Widget committeeLoadFeedback(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  spacing: DesignSpace.item,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(committeeSaveError(context, error)),
    TmsButton(
      label: context.tr('workspaces.try_again'),
      outlined: true,
      onPressed: retry,
    ),
  ],
);

/// A save failure other than the field's own, just above the button.
Widget _formError(BuildContext context, Object error) => Semantics(
  liveRegion: true,
  child: Text(
    committeeSaveError(context, error),
    style: const TextStyle(color: DesignColor.red),
  ),
);

/// The shared schedule form, writing a committee meeting: the lead is the
/// chair and the note is the agenda.
class _MeetingForm extends ConsumerWidget {
  const _MeetingForm({required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = committeeBoardProvider(workspaceId);
    final board = ref.watch(provider);
    return SpecialScheduleForm(
      copy: 'committee.schedule',
      titleError: CommitteeInputError.title,
      errorMessage: committeeSaveError,
      busy: board.value?.saving == true,
      ready: board.hasValue && !board.isLoading,
      loadFeedback: switch (board.error) {
        final error? => committeeLoadFeedback(
          context,
          error,
          () => ref.invalidate(provider),
        ),
        null => null,
      },
      onSave: (SpecialScheduleDraft draft) => ref
          .read(provider.notifier)
          .add(
            CommitteeDraft(
              section: WorkspaceSection.meetings,
              title: draft.title,
              date: draft.date,
              time: draft.time,
              venue: draft.venue,
              owner: draft.lead,
              note: draft.note,
            ),
          ),
    );
  }
}
