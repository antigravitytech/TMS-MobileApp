import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../specials/presentation/widgets/special_compose.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_vendor_board.dart';
import '../../application/live_event_programme.dart';
import '../../domain/event_programme_item.dart';
import 'event_programme.dart';

part 'event_programme_forms.dart';
part 'event_programme_retime.dart';

class LiveEventProgrammeScreen extends ConsumerWidget {
  const LiveEventProgrammeScreen({super.key, required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveEventProgrammeProvider(workspaceId);
    final snapshot = ref.watch(provider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _programmeLoadError(context, error, () => ref.invalidate(provider)),
        ],
      ),
      data: (state) {
        final busy = state.saving || snapshot.isLoading;
        final controller = ref.read(provider.notifier);
        return RefreshIndicator(
          onRefresh: () => busy
              ? Future.value()
              : ref
                    .refresh(provider.future)
                    .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          child: _LiveProgramme(
            workspaceId: workspaceId,
            items: state.items,
            busy: busy,
            controller: controller,
          ),
        );
      },
    );
  }
}

class _LiveProgramme extends StatelessWidget {
  const _LiveProgramme({
    required this.workspaceId,
    required this.items,
    required this.busy,
    required this.controller,
  });
  final String workspaceId;
  final List<EventProgrammeItem> items;
  final bool busy;
  final LiveEventProgramme controller;

  @override
  Widget build(BuildContext context) {
    final current = items
        .where((item) => item.status == EventProgrammeStatus.live)
        .firstOrNull;
    final next = items
        .skip(current == null ? 0 : items.indexOf(current) + 1)
        .where((item) => item.status == EventProgrammeStatus.pending)
        .firstOrNull;
    final time = DateFormat.jm(context.locale.toString());
    String displayTime(String? raw) {
      final start = eventProgrammeTime(raw);
      return start == null ? '–' : time.format(start);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        if (current != null)
          KitCard(
            child: Row(
              spacing: 8,
              children: [
                const Icon(TmsIcons.playFilled),
                Expanded(
                  child: Text(
                    context.tr('event.now', namedArgs: {'name': current.title}),
                  ),
                ),
                KitMiniButton(
                  context.tr(
                    next == null ? 'event.live.programme_finish' : 'event.next',
                  ),
                  onPressed: busy
                      ? null
                      : () => _runProgrammeAction(
                          context,
                          () => controller.advanceRun(current),
                        ),
                ),
              ],
            ),
          )
        else if (next != null)
          DesignButton(
            context.tr('event.run_day'),
            onPressed: busy
                ? null
                : () => _runProgrammeAction(context, controller.startRun),
          ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: DesignSpace.item),
          DesignButton(
            context.tr('event.live.programme_retime'),
            icon: TmsIcons.clock,
            secondary: true,
            onPressed: busy
                ? null
                : () =>
                      _showRetimeForm(context, workspaceId, items.first.start),
          ),
          const SizedBox(height: 14),
        ],
        if (items.isEmpty) const SpecialEmpty('programme'),
        for (final (index, item) in items.indexed)
          EventProgrammeTimelineItem(
            key: ValueKey(item.id),
            time: displayTime(item.start),
            title: item.title,
            duration: item.duration,
            notes: [
              item.location,
              item.owner,
              item.notes,
            ].where((part) => part.isNotEmpty).join(' · '),
            part: item.segment.name,
            now: item.status == EventProgrammeStatus.live,
            past: item.status == EventProgrammeStatus.done,
            last: index == items.length - 1,
            footer: _ProgrammeItemActions(
              item: item,
              workspaceId: workspaceId,
              controller: controller,
              busy: busy,
              moveUp: index > 0,
              moveDown: index < items.length - 1,
              canStart: current == null || index > items.indexOf(current),
            ),
          ),
        // Like the Checklist: the add button follows the list.
        const SizedBox(height: DesignSpace.item),
        DesignButton(
          context.tr('workspaces.sections.programme.add'),
          secondary: true,
          onPressed: busy
              ? null
              : () => _showProgrammeForm(context, workspaceId),
        ),
      ],
    );
  }
}

enum _ProgrammeAction { edit, up, down, pending, live, done, remove }

class _ProgrammeItemActions extends StatelessWidget {
  const _ProgrammeItemActions({
    required this.item,
    required this.workspaceId,
    required this.controller,
    required this.busy,
    required this.moveUp,
    required this.moveDown,
    required this.canStart,
  });

  final EventProgrammeItem item;
  final String workspaceId;
  final LiveEventProgramme controller;
  final bool busy, moveUp, moveDown, canStart;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          context.tr('event.live.programme_status.${item.status.name}'),
        ),
      ),
      PopupMenuButton<_ProgrammeAction>(
        enabled: !busy,
        icon: const Icon(TmsIcons.more),
        tooltip: context.tr('event.live.programme_actions'),
        itemBuilder: (_) => [
          for (final action in _ProgrammeAction.values)
            if (_available(action))
              PopupMenuItem(
                value: action,
                child: Text(
                  context.tr('event.live.programme_action.${action.name}'),
                ),
              ),
        ],
        onSelected: (action) async {
          switch (action) {
            case _ProgrammeAction.edit:
              await _showProgrammeForm(context, workspaceId, item);
            case _ProgrammeAction.remove:
              await _confirmProgrammeRemoval(context, item, controller);
            case _ProgrammeAction.up || _ProgrammeAction.down:
              await _runProgrammeAction(
                context,
                () => controller.move(item, up: action == _ProgrammeAction.up),
              );
            case _ProgrammeAction.pending ||
                _ProgrammeAction.live ||
                _ProgrammeAction.done:
              await _runProgrammeAction(
                context,
                () => controller.setStatus(
                  item,
                  EventProgrammeStatus.values.byName(action.name),
                ),
              );
          }
        },
      ),
    ],
  );

  bool _available(_ProgrammeAction action) => switch (action) {
    _ProgrammeAction.up => moveUp,
    _ProgrammeAction.down => moveDown,
    _ProgrammeAction.live => canStart,
    _ProgrammeAction.pending ||
    _ProgrammeAction.done => item.status.name != action.name,
    _ => true,
  };
}

Future<void> _runProgrammeAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _programmeError(context, error));
  }
}

Widget _programmeLoadError(
  BuildContext context,
  Object error,
  VoidCallback retry,
) => Column(
  spacing: DesignSpace.item,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DesignLabel(_programmeError(context, error)),
    TmsButton(
      label: context.tr('workspaces.try_again'),
      outlined: true,
      onPressed: retry,
    ),
  ],
);

String _programmeError(BuildContext context, Object error) => switch (error) {
  EventProgrammeError.title => context.tr(
    'event.live.programme_title_required',
  ),
  EventProgrammeError.time => context.tr('event.live.programme_time_invalid'),
  EventProgrammeError.duration => context.tr(
    'event.live.programme_duration_invalid',
  ),
  EventProgrammeError.changed => context.tr('event.live.changed'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
