import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/chores_controller.dart';
import '../../../../shared/widgets/tms_avatar.dart';

/// "New chore" sheet: name, who does it, when it's due, points and notes.
Future<void> showChoreAdd(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('chores.new'),
      builder: (_) => _ChoreAddForm(workspaceId: workspaceId),
    );

class _ChoreAddForm extends ConsumerStatefulWidget {
  const _ChoreAddForm({required this.workspaceId});
  final String workspaceId;
  @override
  ConsumerState<_ChoreAddForm> createState() => _ChoreAddFormState();
}

class _ChoreAddFormState extends ConsumerState<_ChoreAddForm> {
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    // The draft starts on the preview's child; live households differ.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(choresControllerProvider(widget.workspaceId).notifier)
            .ensureWho();
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDay(DateTime current, DateTime today) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: today,
      lastDate: DateTime(today.year + 2),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (mounted && chosen != null) {
      ref
          .read(choresControllerProvider(widget.workspaceId).notifier)
          .pickDue(chosen);
    }
  }

  Future<void> _save() async {
    final notifier = ref.read(
      choresControllerProvider(widget.workspaceId).notifier,
    );
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = context.tr('workspaces.try_again');
    final invalid = context.tr('chores.need_name');
    final added = context.tr(
      'chores.added',
      namedArgs: {
        'name': ref
            .read(choresControllerProvider(widget.workspaceId))
            .draft
            .who,
      },
    );
    final outcome = await notifier.add(
      _name.text,
      context.tr('chores.example'),
    );
    if (!mounted) return;
    if (outcome == ChoreAdded.invalid) return designToast(context, invalid);
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(outcome == ChoreAdded.added ? added : failed),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext c) {
    final d = ref.watch(choresControllerProvider(widget.workspaceId)).draft;
    final people = ref.watch(choreAssigneesProvider(widget.workspaceId));
    final who = people.where((p) => p.name == d.who).firstOrNull;
    final actions = ref.read(
      choresControllerProvider(widget.workspaceId).notifier,
    );
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: c.muted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KitInput(
          controller: _name,
          hint: c.tr('chores.placeholder'),
          autofocus: true,
        ),
        const SizedBox(height: 16),
        Text(c.tr('chores.who'), style: label),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              for (final person in people)
                _Person(
                  name: person.name,
                  photo: person.photo,
                  selected: d.who == person.name,
                  onTap: () => actions.pickWho(person.name),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(c.tr('chores.due'), style: label),
        const SizedBox(height: 8),
        Builder(
          builder: (c) {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final tomorrow = today.add(const Duration(days: 1));
            final due = d.dueOn(now);
            final picked = due != today && due != tomorrow;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TmsChip(
                  label: c.tr('chores.dues.today'),
                  selected: due == today,
                  onTap: () => actions.pickDue(today),
                ),
                TmsChip(
                  label: c.tr('chores.dues.tomorrow'),
                  selected: due == tomorrow,
                  onTap: () => actions.pickDue(tomorrow),
                ),
                TmsChip(
                  label: picked
                      ? DateFormat.MMMEd(c.locale.toString()).format(due)
                      : c.tr('chores.pick_date'),
                  icon: TmsIcons.calendar,
                  selected: picked,
                  onTap: () => _pickDay(due, today),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.tr('chores.points'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    // Household people without an app account can't earn.
                    c.tr(
                      who == null || who.earns
                          ? 'chores.points_hint'
                          : 'chores.points_need_account',
                      namedArgs: {'name': d.who},
                    ),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
              ),
            ),
            if (who == null || who.earns) ...[
              _Step('−', c.tr('chores.fewer'), () => actions.stepPoints(-5)),
              const SizedBox(width: 6),
              KitPoints(d.points, large: true),
              const SizedBox(width: 6),
              _Step('+', c.tr('chores.more'), () => actions.stepPoints(5)),
            ],
          ],
        ),
        const SizedBox(height: 16),
        TmsTextField(
          label: c.tr('chores.notes'),
          hint: c.tr('chores.notes_hint'),
          labelStyle: label,
          minLines: 2,
          maxLines: 4,
          onChanged: actions.note,
        ),
        const SizedBox(height: 20),
        DesignButton(c.tr('chores.add'), onPressed: _save),
      ],
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({
    required this.name,
    required this.selected,
    required this.onTap,
    this.photo,
  });
  final String name;
  final String? photo;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 58,
        child: Column(
          spacing: 6,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: DesignMotion.curve,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 3,
                  color: selected ? DesignColor.purple : Colors.transparent,
                ),
              ),
              child: TmsAvatar(name: name, photo: photo, size: 36),
            ),
            Text(
              name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? c.foreground : c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.symbol, this.label, this.onTap);
  final String symbol, label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.raised,
          border: Border.all(color: c.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ExcludeSemantics(
          child: Text(
            symbol,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ),
  );
}
