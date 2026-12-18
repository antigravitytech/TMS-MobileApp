part of 'new_project_deliverable.dart';

/// A task being planned: its name, how long it takes and who does it.
class _TaskRow extends ConsumerWidget {
  const _TaskRow(
    this.task, {
    super.key,
    required this.item,
    required this.at,
    required this.giver,
    required this.lead,
    required this.autofocus,
    required this.onEnter,
  });
  final TemplateTask task;
  final TemplateDeliverable item;
  final int at;
  final String? giver;

  /// Who gets it when nobody is picked.
  final String lead;
  final bool autofocus;
  final VoidCallback onEnter;

  Future<void> _person(
    BuildContext context,
    WidgetRef ref,
    String? who,
    List<String> team,
  ) async {
    final n = ref.read(newProjectProvider.notifier);
    void give(String? to) =>
        n.updateTask(item.key, task.uid, (t) => t.copyWith(owner: () => to));
    if (giver != null) return give(who == giver ? null : giver);
    final people = ref.read(newProjectPeopleProvider);
    final to = await _pickPerson(
      context,
      people,
      team,
      title: task.title.isEmpty
          ? context.tr('project.te.task_name')
          : task.title,
      selected: who,
      none: context.tr(
        'project.wp.goes_to',
        namedArgs: {'name': people.firstOf(lead)},
      ),
    );
    if (to != null) give(to.isEmpty ? null : to);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final n = ref.read(newProjectProvider.notifier);
    final people = ref.watch(newProjectPeopleProvider);
    final team = d.workers;
    final who = team.contains(task.owner) ? task.owner : null;
    final last = item.tasks.length < 2;
    Widget step(IconData icon, String label, int days) => KitIconButton(
      icon: icon,
      tooltip: context.tr(label),
      onPressed: days < 1 || days > 250
          ? null
          : () => n.setDays(item.key, task.uid, days),
    );
    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            spacing: 4,
            children: [
              Expanded(
                child: TmsTextField(
                  label: context.tr('project.te.task_name'),
                  hideLabel: true,
                  hint: context.tr('project.te.task_ph'),
                  initialValue: task.title,
                  maxLength: 200,
                  autofocus: autofocus,
                  fillColor: context.background,
                  onChanged: (v) => n.updateTask(
                    item.key,
                    task.uid,
                    (t) => t.copyWith(title: v),
                  ),
                  onSubmitted: (_) => onEnter(),
                ),
              ),
              PopupMenuButton<VoidCallback>(
                icon: Icon(TmsIcons.more, color: context.muted),
                tooltip: context.tr('project.wp.more'),
                onSelected: (run) => run(),
                itemBuilder: (menu) => [
                  for (final (key, on, run) in [
                    (
                      'projects.wizard.up',
                      at > 0,
                      () => n.moveTask(item.key, at, at - 1),
                    ),
                    (
                      'projects.wizard.down',
                      at < item.tasks.length - 1,
                      () => n.moveTask(item.key, at, at + 1),
                    ),
                    (
                      'project.te.remove_task',
                      !last,
                      () => n.removeTask(item.key, task.uid),
                    ),
                  ])
                    if (on)
                      PopupMenuItem(value: run, child: Text(menu.tr(key))),
                ],
              ),
            ],
          ),
          Row(
            spacing: 6,
            children: [
              step(
                TmsIcons.removeCircle,
                'project.wp.fewer',
                task.duration - 1,
              ),
              Text(
                context.plural('project.wp.days', task.duration),
                style: const TextStyle(fontSize: 13),
              ),
              step(TmsIcons.add, 'project.wp.more_days', task.duration + 1),
              const Spacer(),
              if (team.length > 1)
                Flexible(
                  flex: 4,
                  child: TmsChip(
                    label: who == null
                        ? context.tr(
                            'project.wp.goes_to',
                            namedArgs: {'name': people.firstOf(lead)},
                          )
                        : people.firstOf(who),
                    compact: true,
                    selected: giver != null && who == giver,
                    icon: who == null ? TmsIcons.addPerson : null,
                    leading: who == null
                        ? null
                        : PersonFace(
                            people.nameOf(who),
                            size: 22,
                            photo: people.photoOf(who),
                          ),
                    onTap: () => _person(context, ref, who, team),
                  ),
                ),
            ],
          ),
          if (modeLevel(d.mode) >= 1)
            TmsTextField(
              // The hours follow the days, so they're typed afresh then.
              key: ValueKey(task.duration),
              label: context.tr('project.te.hours'),
              initialValue: '${task.effort}',
              keyboardType: TextInputType.number,
              fillColor: context.background,
              onChanged: (v) => n.updateTask(
                item.key,
                task.uid,
                (t) => t.copyWith(effort: (budgetOf(v) ?? 0).round().abs()),
              ),
            ),
        ],
      ),
    );
  }
}
