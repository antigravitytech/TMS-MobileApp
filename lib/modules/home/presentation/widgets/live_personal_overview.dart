part of '../live_space_dashboard.dart';

class _LivePersonalOverview extends StatelessWidget {
  const _LivePersonalOverview({
    required this.workspace,
    required this.account,
    required this.onSelect,
    required this.createdTasks,
    required this.onCreated,
  });

  final LocalWorkspace workspace;
  final Account account;
  final ValueChanged<WorkspaceSection> onSelect;
  final List<TaskItem> createdTasks;
  final ValueChanged<TaskItem> onCreated;

  @override
  Widget build(BuildContext context) {
    final fromServer = workspace
        .items(WorkspaceSection.tasks)
        .where((row) => row.status != WorkspaceStatus.done);
    final knownIds = {for (final row in workspace.records) row.id};
    final attention = [
      for (final task in createdTasks)
        if (!knownIds.contains(task.id) && task.scopes.contains(TaskScope.mine))
          WorkspaceRecord(
            id: task.id,
            section: WorkspaceSection.tasks,
            title: task.title,
            date: task.due,
          ),
      ...fromServer,
    ].take(5);
    final metricSections = [
      (WorkspaceSection.clients, TmsIcons.person, DesignColor.blue),
      (WorkspaceSection.invoices, TmsIcons.card, DesignColor.green),
      (WorkspaceSection.time, TmsIcons.timer, DesignColor.amber),
      (WorkspaceSection.proposals, TmsIcons.file, DesignColor.purple),
    ];
    String metricValue(WorkspaceSection section) {
      final rows = workspace.items(section);
      final locale = context.locale.toString();
      return switch (section) {
        WorkspaceSection.invoices => NumberFormat.simpleCurrency(
          locale: locale,
          name: 'NGN',
        ).format(rows.fold<int>(0, (sum, row) => sum + row.paid) / 100),
        WorkspaceSection.time => context.tr(
          'individual.hours',
          namedArgs: {
            'n': NumberFormat.decimalPattern(
              locale,
            ).format(rows.fold<int>(0, (sum, row) => sum + row.duration) / 60),
          },
        ),
        WorkspaceSection.proposals =>
          NumberFormat.decimalPattern(locale).format(
            rows.where((row) => row.status != WorkspaceStatus.done).length,
          ),
        _ => NumberFormat.decimalPattern(locale).format(rows.length),
      };
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          context.tr('home.greeting', namedArgs: {'name': account.firstName}),
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 20),
        LiveQuickTaskEntry(workspaceId: workspace.id, onCreated: onCreated),
        const SizedBox(height: 20),
        DesignTitle(context.tr('individual.your_business')),
        const SizedBox(height: 12),
        IndividualKpiGrid(
          children: [
            for (final (section, icon, color) in metricSections)
              IndividualKpi(
                icon: icon,
                color: color,
                value: metricValue(section),
                label: context.tr(switch (section) {
                  WorkspaceSection.invoices => 'home.live_invoice_payments',
                  WorkspaceSection.time => 'home.live_hours_logged',
                  WorkspaceSection.proposals => 'individual.open_proposals',
                  _ => 'workspaces.sections.${section.name}.title',
                }),
                onTap: () => onSelect(section),
              ),
          ],
        ),
        const SizedBox(height: 22),
        DesignTitle(context.tr('individual.coming_up')),
        const SizedBox(height: 12),
        if (attention.isEmpty) DesignLabel(context.tr('home.live_empty')),
        for (final record in attention)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => onSelect(WorkspaceSection.tasks),
              child: _LiveRecordCard(record),
            ),
          ),
      ],
    );
  }
}
