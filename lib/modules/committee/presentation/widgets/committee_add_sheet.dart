import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../home/data/live_space_projection.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../../specials/presentation/widgets/special_schedule_form.dart';
import '../../application/committee_board.dart';
import '../../data/committee_repository.dart';

part 'committee_discussion_form.dart';

class CommitteeQuickAdd extends StatelessWidget {
  const CommitteeQuickAdd({super.key, required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context) => WorkspaceQuickAdd(
    kind: WorkspaceKind.committee,
    sections: liveWorkspaceSections[WorkspaceKind.committee],
    onSection: (section) => showCommitteeAdd(context, workspaceId, section),
  );
}

Future<void> showCommitteeAdd(
  BuildContext context,
  String workspaceId,
  WorkspaceSection section,
) async {
  await designSheet<void>(
    context,
    title: context.tr(switch (section) {
      WorkspaceSection.meetings => 'workspace_quick_add.schedule_meeting',
      WorkspaceSection.minutes => 'workspace_quick_add.take_minutes',
      WorkspaceSection.decisions => 'workspace_quick_add.put_to_vote',
      _ => 'committee.live.add_action',
    }),
    builder: (_) => switch (section) {
      WorkspaceSection.minutes || WorkspaceSection.decisions =>
        _CommitteeDiscussionForm(workspaceId: workspaceId, section: section),
      _ => _CommitteeForm(workspaceId: workspaceId, section: section),
    },
  );
}

String committeeSaveError(
  BuildContext context,
  Object error,
) => switch (error) {
  CommitteeInputError.title => context.tr('committee.live.title_required'),
  CommitteeInputError.date => context.tr('committee.live.date_required'),
  CommitteeInputError.minutes => context.tr('committee.live.minutes_required'),
  CommitteeInputError.options => context.tr('committee.live.options_required'),
  CommitteeInputError.existingDecision => context.tr(
    'committee.live.existing_decision',
  ),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};

class _CommitteeForm extends ConsumerWidget {
  const _CommitteeForm({required this.workspaceId, required this.section});

  final String workspaceId;
  final WorkspaceSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = committeeBoardProvider(workspaceId);
    final board = ref.watch(provider);
    final meeting = section == WorkspaceSection.meetings;
    return SpecialScheduleForm(
      busy: board.isLoading || board.value?.saving == true,
      ready: board.value != null,
      errorMessage: committeeSaveError,
      dateKey: meeting
          ? 'committee.live.meeting_date'
          : 'committee.live.action_due',
      timeKey: meeting ? 'committee.live.time' : null,
      venueKey: meeting ? 'committee.live.venue' : null,
      leadKey: meeting ? 'committee.live.chair' : 'committee.live.owner',
      noteKey: meeting ? 'committee.live.agenda' : 'committee.live.note',
      loadFeedback: switch (board.error) {
        final error? => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesignLabel(committeeSaveError(context, error)),
            OutlinedButton(
              onPressed: () => ref.invalidate(provider),
              child: Text(context.tr('workspaces.try_again')),
            ),
          ],
        ),
        null => null,
      },
      onSave: (draft) => ref
          .read(provider.notifier)
          .add(
            CommitteeDraft(
              section: section,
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
