part of '../live_space_dashboard.dart';

final _later = DateTime(9999);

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
            fields: {
              if (task.reference.isNotEmpty) 'key': task.reference,
              'priority': task.priority.code,
              if (task.project.isNotEmpty) 'project': task.project,
            },
          ),
      ...fromServer,
    ]..sort((a, b) => (a.date ?? _later).compareTo(b.date ?? _later));
    final watch = gigToWatch(workspace.items(WorkspaceSection.gigs));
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 88),
      children: [
        IndividualGreeting(account.firstName),
        const SizedBox(height: 14),
        LiveQuickTaskEntry(workspaceId: workspace.id, onCreated: onCreated),
        const SizedBox(height: 22),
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
        if (watch != null) ...[
          const SizedBox(height: 22),
          IndividualHeading(
            context.tr('individual.gig_to_watch'),
            link: context.tr('individual.all_gigs'),
            onLink: () => onSelect(WorkspaceSection.gigs),
          ),
          const SizedBox(height: 12),
          IndividualGigWatch(gig: watch, onTap: () => openGig(context, watch)),
        ],
        const SizedBox(height: 22),
        IndividualHeading(
          context.tr('individual.coming_up'),
          count: attention.length,
          link: context.tr('individual.view_all'),
          onLink: () => onSelect(WorkspaceSection.tasks),
        ),
        const SizedBox(height: 12),
        if (attention.isEmpty)
          DesignCard(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: DesignLabel(context.tr('home.live_empty'), centered: true),
          )
        else
          KitList(
            children: [
              for (final record in attention.take(5))
                IndividualTaskRow(
                  key: ValueKey(record.id),
                  task: record,
                  onTap: () => onSelect(WorkspaceSection.tasks),
                ),
            ],
          ),
        const SizedBox(height: 16),
        const IndividualRhythm(),
      ],
    );
  }
}
