part of '../task_detail_screen.dart';

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.label, this.color, {this.dot = false});
  final String label;
  final Color color;
  final bool dot;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          CircleAvatar(radius: 3, backgroundColor: color),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _PersonCard extends StatelessWidget {
  const _PersonCard(this.name, this.role);
  final String name, role;
  @override
  Widget build(BuildContext context) {
    final (initials, color) = kitPerson(name);
    return DesignCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: color,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: DesignColor.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role,
                  style: TextStyle(color: context.muted, fontSize: 11),
                ),
                Text(
                  name.isEmpty ? '–' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard(this.task);
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final current = switch (task.status) {
      TaskStatus.completed || TaskStatus.closed => 3,
      TaskStatus.submitted => 2,
      TaskStatus.inProgress || TaskStatus.returned => 1,
      TaskStatus.notStarted => 0,
    };
    final locale = context.locale.toString();
    String day(DateTime? date) =>
        date == null ? '–' : DateFormat('d MMM', locale).format(date);
    final moved =
        task.originalDue != null &&
        task.due != null &&
        !DateUtils.isSameDay(task.originalDue, task.due);
    final steps = [
      context.tr('common.not_started'),
      context.tr('common.in_progress'),
      context.tr('common.submitted'),
      context.tr('common.completed'),
    ];
    return DesignCard(
      child: Column(
        children: [
          Stack(
            children: [
              Positioned(
                top: 15,
                left: 0,
                right: 0,
                child: FractionallySizedBox(
                  widthFactor: (steps.length - 1) / steps.length,
                  child: SizedBox(
                    height: 2,
                    child: ColoredBox(
                      color: context.outline,
                      child: FractionallySizedBox(
                        widthFactor: current / (steps.length - 1),
                        alignment: AlignmentDirectional.centerStart,
                        child: const ColoredBox(color: DesignColor.purple),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(
                      child: Column(
                        children: [
                          SizedBox(
                            height: 32,
                            child: Center(
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: i < current
                                    ? DesignColor.purple
                                    : (i == current
                                          ? context.background
                                          : context.raised),
                                child: i < current
                                    ? const Icon(
                                        TmsIcons.check,
                                        size: 16,
                                        color: DesignColor.ink,
                                      )
                                    : i == current
                                    ? Container(
                                        width: 11,
                                        height: 11,
                                        decoration: const BoxDecoration(
                                          color: DesignColor.purple,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            steps[i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: i == current
                                  ? context.foreground
                                  : context.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: context.outline, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              _TargetCell(
                context.tr('tasks.original_target'),
                day(task.originalDue ?? task.due),
                context.tr('tasks.never_changes'),
              ),
              _TargetCell(
                context.tr('tasks.current_target'),
                taskDueText(context, task.due, done: task.done),
                moved
                    ? context.tr('tasks.moved_target')
                    : context.tr('tasks.on_original_date'),
                highlight: true,
              ),
              _TargetCell(
                context.tr('common.completed'),
                task.done
                    ? day(task.completedAt ?? DateTime.now())
                    : context.tr('tasks.not_yet'),
                context.tr('tasks.set_on_approval'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TargetCell extends StatelessWidget {
  const _TargetCell(
    this.label,
    this.value,
    this.caption, {
    this.highlight = false,
  });
  final String label, value, caption;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          style: TextStyle(fontSize: 11, color: context.muted),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: highlight ? DesignColor.amber : context.foreground,
          ),
        ),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: context.muted),
        ),
      ],
    ),
  );
}
