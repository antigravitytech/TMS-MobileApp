part of '../task_forms.dart';

/// Project or team choices for [type].
List<(String, String)> _taskPlaces(TaskType type, TaskOptions options) =>
    switch (type) {
      TaskType.project => options.projects,
      TaskType.team => options.teams,
      _ => const [],
    };

/// The project or team a task belongs to, or the recurring schedule.
class _TaskPlaceCard extends StatelessWidget {
  const _TaskPlaceCard({
    required this.type,
    required this.places,
    required this.chosen,
    required this.onChanged,
  });
  final TaskType type;
  final List<(String, String)> places;
  final (String, String)? chosen;
  final ValueChanged<(String, String)> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await designSheet<(String, String)>(
      context,
      title: taskTypeText(context, type),
      builder: (sheet) => Column(
        children: [
          for (final p in places)
            ListTile(
              title: Text(p.$2),
              trailing: p == chosen ? const Icon(TmsIcons.check) : null,
              onTap: () => Navigator.pop(sheet, p),
            ),
        ],
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final recurring = type == TaskType.recurring;
    return DesignCard(
      onTap: places.isEmpty ? null : () => _pick(context),
      child: Row(
        children: [
          Icon(
            recurring ? TmsIcons.history : TmsIcons.work,
            color: recurring ? DesignColor.teal : context.lavender,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              recurring
                  ? context.tr('tasks.every_weekday_by_5_00_pm')
                  : chosen?.$2 ?? context.tr('tasks.none_to_pick'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          if (places.length > 1)
            Icon(TmsIcons.chevronNext, size: 16, color: context.muted),
        ],
      ),
    );
  }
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
