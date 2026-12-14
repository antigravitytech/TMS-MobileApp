import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../../admin/presentation/widgets/invite_sheet.dart';
import '../../../authentication/application/account_session.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_board.dart';
import '../../data/event_board_repository.dart';
import '../../../../shared/widgets/tms_icon_action.dart';

part 'live_event_board_forms.dart';

/// The event checklist (`prep`) or notices, from the Space API.
class LiveEventBoard extends ConsumerWidget {
  const LiveEventBoard({
    super.key,
    required this.workspaceId,
    this.notices = false,
  });

  final String workspaceId;
  final bool notices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = eventBoardProvider(workspaceId);
    final snapshot = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    Future<void> remove(String message, Future<void> Function() action) async {
      final ok = await showTmsConfirmDialog(
        context,
        title: context.tr('workspaces.remove'),
        message: message,
        confirmLabel: context.tr('workspaces.remove'),
        icon: TmsIcons.delete,
        destructive: true,
      );
      if (!ok || !context.mounted) return;
      await _act(context, action);
    }

    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(DesignSpace.page),
        children: [
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        ],
      ),
      data: (state) {
        final busy = state.saving || snapshot.isLoading;
        final space = state.space;
        return RefreshIndicator(
          onRefresh: () => busy
              ? Future.value()
              : ref
                    .refresh(provider.future)
                    .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          child: notices
              ? SpecialNotices(
                  workspaceId: workspaceId,
                  notices: space.items(WorkspaceSection.notices).toList()
                    ..sort(
                      (a, b) => (b.date ?? DateTime(0)).compareTo(
                        a.date ?? DateTime(0),
                      ),
                    ),
                  intro: 'event.live.notices_intro',
                  composer: _EventNoticeComposer(workspaceId: workspaceId),
                  onRemove: busy
                      ? null
                      : (notice) => remove(
                          context.tr('event.live.remove_notice_confirm'),
                          () => controller.removeNotice(notice),
                        ),
                )
              : _Checklist(
                  workspaceId: workspaceId,
                  space: space,
                  busy: busy,
                  onStage: (todo, stage) =>
                      _act(context, () => controller.setTodoStage(todo, stage)),
                  onRemove: (todo) => remove(
                    context.tr(
                      'workspaces.remove_prompt',
                      namedArgs: {'title': todo.title},
                    ),
                    () => controller.removeTodo(todo),
                  ),
                ),
        );
      },
    );
  }
}

/// To-dos, with each assignee's name in place of their user id.
class _Checklist extends ConsumerWidget {
  const _Checklist({
    required this.workspaceId,
    required this.space,
    required this.busy,
    required this.onStage,
    required this.onRemove,
  });

  final String workspaceId;
  final LocalWorkspace space;
  final bool busy;
  final void Function(WorkspaceRecord, int) onStage;
  final ValueChanged<WorkspaceRecord> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {
      for (final person
          in ref.watch(eventMembersProvider(workspaceId)).value ??
              const <TmsMember>[])
        person.id: person.name,
    };
    return SpecialStageList(
      workspace: space,
      section: WorkspaceSection.prep,
      records: [
        for (final todo in space.items(WorkspaceSection.prep))
          todo.copyWith(person: names[todo.person] ?? todo.person),
      ],
      stages: eventChecklistStatuses,
      copy: 'event.checklist',
      addLabelKey: 'event.live.add_todo',
      personKey: 'event.live.owner_line',
      busy: busy,
      onAdd: () => showEventTodoForm(context, workspaceId),
      onStage: onStage,
      recordActions: (todo) => TmsIconAction(
        icon: TmsIcons.delete,
        tooltip: context.tr('workspaces.remove'),
        onTap: busy ? null : () => onRemove(todo),
      ),
    );
  }
}

Future<void> _act(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on Exception catch (error) {
    if (context.mounted) designToast(context, eventBoardError(context, error));
  }
}

Widget _loadFeedback(BuildContext context, Object error, VoidCallback retry) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(eventBoardError(context, error)),
        TmsButton(
          label: context.tr('workspaces.try_again'),
          outlined: true,
          onPressed: retry,
        ),
      ],
    );

String eventBoardError(BuildContext context, Object error) => switch (error) {
  EventBoardError.todo => context.tr('event.live.todo_required'),
  EventBoardError.notice => context.tr('event.live.notice_required'),
  EventBoardError.changed => context.tr('event.live.changed'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
