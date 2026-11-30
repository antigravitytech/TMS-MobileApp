part of '../task_forms.dart';

class _TaskDueOptions extends StatelessWidget {
  const _TaskDueOptions({
    required this.due,
    required this.custom,
    required this.today,
    required this.friday,
    required this.onChanged,
  });

  final DateTime due, today, friday;
  final bool custom;
  final void Function(DateTime day, {required bool custom}) onChanged;

  Future<void> _pickDate(BuildContext context) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: due,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (context.mounted && chosen != null) onChanged(chosen, custom: true);
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final day in [today, today.add(const Duration(days: 1)), friday])
        _TaskChip(
          taskDueText(context, day),
          selected: !custom && DateUtils.isSameDay(due, day),
          onTap: () => onChanged(day, custom: false),
        ),
      _TaskChip(
        custom
            ? MaterialLocalizations.of(context).formatShortDate(due)
            : context.tr('tasks.pick_a_date'),
        selected: custom,
        onTap: () => _pickDate(context),
      ),
    ],
  );
}

class _TaskChip extends StatelessWidget {
  const _TaskChip(
    this.label, {
    this.selected = false,
    this.color,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final Color? color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TmsChip(
    label: label,
    selected: selected,
    onTap: onTap,
    color: color,
    dot: color != null,
  );
}

class _TaskPrivacy extends StatelessWidget {
  const _TaskPrivacy({
    required this.value,
    required this.onChanged,
    required this.attachments,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget attachments;
  Widget tile(BuildContext context, IconData icon) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: context.raised,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: context.outline),
    ),
    child: Icon(icon, size: 20, color: context.lavender),
  );
  @override
  Widget build(BuildContext context) => DesignCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              tile(context, TmsIcons.lock),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('tasks.confidential'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      context.tr(
                        'tasks.only_the_assignee_assigner_and_watchers',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => onChanged(!value),
                child: Semantics(
                  label: context.tr('tasks.confidential'),
                  toggled: value,
                  child: AnimatedContainer(
                    duration: DesignMotion.fast,
                    width: 52,
                    height: 32,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: value
                          ? DesignColor.purple
                          : context.foreground.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AnimatedAlign(
                      duration: DesignMotion.fast,
                      alignment: value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: context.foreground,
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: context.outline),
        attachments,
      ],
    ),
  );
}

/// Standalone, Project, Team or Recurring.
class _TaskTypeSwitch extends StatelessWidget {
  const _TaskTypeSwitch({required this.type, required this.onChanged});
  final TaskType type;
  final ValueChanged<TaskType> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.outline),
    ),
    child: Row(
      children: [
        for (final t in TaskType.values)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(t),
              child: AnimatedContainer(
                duration: DesignMotion.fast,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: type == t ? context.raised : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: FittedBox(
                  child: Text(
                    taskTypeText(context, t),
                    style: TextStyle(
                      fontSize: 12,
                      color: type == t ? context.foreground : context.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The row of people a new task can be assigned to.
class _TaskAssignees extends StatelessWidget {
  const _TaskAssignees({
    required this.people,
    required this.selected,
    required this.label,
    required this.onSelected,
  });
  final List<TaskPerson> people;
  final TaskPerson selected;
  final String Function(TaskPerson) label;
  final ValueChanged<TaskPerson> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final p in people)
          SizedBox(
            width: 68,
            child: Semantics(
              button: true,
              selected: p.id == selected.id,
              child: GestureDetector(
                onTap: () => onSelected(p),
                child: Column(
                  spacing: 6,
                  children: [
                    AnimatedContainer(
                      duration: DesignMotion.fast,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: p.id == selected.id
                              ? DesignColor.purple
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: kitPerson(p.name).$2,
                        child: Text(
                          kitPerson(p.name).$1,
                          style: const TextStyle(
                            color: DesignColor.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      label(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: p.id == selected.id
                            ? context.foreground
                            : context.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
