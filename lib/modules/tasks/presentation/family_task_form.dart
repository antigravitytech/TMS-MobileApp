import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../../shared/widgets/tms_unsaved_guard.dart';
import '../application/family_task_composer.dart';
import '../domain/task.dart';
import 'tasks_screen.dart' show taskErrorMessage;
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/family_task_added.dart';
part 'widgets/family_task_parts.dart';

/// The family "What needs doing?" form: a chore, homework, errand or
/// reminder for one or more people, due today, tomorrow or at the weekend.
class FamilyTaskForm extends ConsumerStatefulWidget {
  const FamilyTaskForm({super.key, required this.options});
  final TaskOptions options;

  @override
  ConsumerState<FamilyTaskForm> createState() => _FamilyTaskFormState();
}

class _FamilyTaskFormState extends ConsumerState<FamilyTaskForm> {
  final _title = TextEditingController();

  /// Everyone in the household, me included, by name.
  late final List<TaskPerson> _people = [
    widget.options.me,
    ...widget.options.people.where((p) => p.id != widget.options.me.id),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _setTitle(String text) {
    _title.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    ref.read(familyTaskComposerProvider.notifier).title(text);
  }

  Future<void> _pickDay(FamilyTaskState state) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: state.due,
      firstDate: state.today,
      lastDate: DateTime(state.today.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (mounted && chosen != null) {
      ref.read(familyTaskComposerProvider.notifier).due(chosen);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final error = await ref
        .read(familyTaskComposerProvider.notifier)
        .submit(_people, homeworkNote: context.tr('family_task.homework_note'));
    if (error != null && mounted) {
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(familyTaskComposerProvider);
    final composer = ref.read(familyTaskComposerProvider.notifier);
    final tone = _tone(context, state.kind);
    final added = state.added;
    final meId = widget.options.me.id;
    String label() => state.people.isEmpty
        ? context.tr('family_task.no_one')
        : context.plural('family_task.create', state.people.length);
    return UnsavedChangesGuard(
      dirty: _title.text.trim().isNotEmpty && added == null && !state.busy,
      titleKey: 'tasks.discard_title',
      messageKey: 'tasks.discard_body',
      child: DesignPage(
        title: context.tr('family_task.title'),
        headerTop: 12,
        gap: DesignSpace.section,
        leading: DesignIcon(
          icon: TmsIcons.close,
          label: context.tr('common.back'),
          onPressed: () => context.router.maybePop(),
        ),
        footer: added != null
            ? null
            : TmsButton(
                label: '${state.kind.emoji}  ${label()}',
                busy: state.busy,
                busyLabel: context.tr('family_task.creating'),
                outlined: true,
                onPressed: state.ready ? _submit : null,
              ),
        children: [
          if (added != null)
            _FamilyTaskAdded(
              emoji: state.kind.emoji,
              count: added.length,
              names: [
                for (final p in added)
                  p.id == meId ? context.tr('family_task.you') : p.firstName,
              ].join(', '),
              onClose: () => context.router.maybePop(),
              onAnother: () {
                _title.clear();
                composer.another();
              },
            )
          else ...[
            _KindTiles(kind: state.kind, onChanged: composer.kind),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: DesignSpace.label,
              children: [
                TmsTextField(
                  label: context.tr('family_task.title'),
                  hideLabel: true,
                  controller: _title,
                  autofocus: true,
                  hint: context.tr('family_task.ph.${state.kind.name}'),
                  onChanged: composer.title,
                ),
                AnimatedSwitcher(
                  duration: DesignMotion.fast,
                  child: Wrap(
                    key: ValueKey(state.kind),
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 1; i <= 4; i++)
                        Builder(
                          builder: (context) {
                            final idea = context.tr(
                              'family_task.ideas.${state.kind.name}_$i',
                            );
                            final picked = state.title == idea;
                            return TmsChip(
                              label: idea,
                              compact: true,
                              selected: picked,
                              color: picked ? tone : null,
                              onTap: () => _setTitle(idea),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.label,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('family_task.who'),
                        style: TextStyle(fontSize: 12.5, color: context.muted),
                      ),
                    ),
                    if (_people.length > 1)
                      GestureDetector(
                        onTap: () =>
                            composer.everyone(_people.map((p) => p.id)),
                        child: Text(
                          context.tr('family_task.everyone'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.lavender,
                          ),
                        ),
                      ),
                  ],
                ),
                _FamilyPeople(
                  people: _people,
                  selected: state.people,
                  meId: meId,
                  onToggle: composer.toggle,
                ),
                if (_people.length <= 1)
                  DesignLabel(context.tr('family_task.invite_hint')),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.label,
              children: [
                Text(
                  context.tr('family_task.when'),
                  style: TextStyle(fontSize: 12.5, color: context.muted),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final day in FamilyTaskDay.values)
                      TmsChip(
                        label: context.tr('family_task.${day.name}'),
                        selected: state.day == day,
                        onTap: () => composer.due(state.dayOf(day)),
                      ),
                    TmsChip(
                      label: state.day == null
                          ? MaterialLocalizations.of(
                              context,
                            ).formatShortDate(state.due)
                          : context.tr('family_task.pick'),
                      icon: TmsIcons.calendar,
                      selected: state.day == null,
                      onTap: () => _pickDay(state),
                    ),
                  ],
                ),
              ],
            ),
            if (state.kind == FamilyTaskKind.homework)
              _ParentCheck(
                value: state.parentChecks,
                onChanged: composer.parentChecks,
              ),
          ],
        ],
      ),
    );
  }
}
