part of 'workspace_ui.dart';

/// The Individual and Family tab bars. Every screen shows the same live
/// counts on the Family Chores and School tabs.
class WorkspaceNavigation extends ConsumerWidget {
  const WorkspaceNavigation({
    super.key,
    required this.kind,
    required this.active,
    this.section,
  });
  final WorkspaceKind kind;
  final TmsRoute active;
  final WorkspaceSection? section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = kind == WorkspaceKind.family
        ? ref.watch(familyNavBadgesProvider)
        : const <WorkspaceSection, int>{};
    final home = (
      TmsRoute.home,
      'common.home',
      kind == WorkspaceKind.family ? TmsIcons.home : TmsIcons.dashboard,
      0,
    );
    const more = (TmsRoute.more, 'common.more', TmsIcons.more, 0);
    final chat = (TmsRoute.chat, 'common.chat', TmsIcons.chat, 0);
    final sections = switch (kind) {
      WorkspaceKind.individual => [
        WorkspaceSection.gigs,
        WorkspaceSection.time,
        WorkspaceSection.invoices,
      ],
      WorkspaceKind.family => WorkspaceKind.familyNavSections,
      _ => <WorkspaceSection>[],
    };
    String label(WorkspaceSection s) => s == WorkspaceSection.time
        ? 'more.tools.time'
        : 'workspaces.sections.${s.name}.title';
    final List<DesignTab> tabs = switch (kind) {
      WorkspaceKind.business => DesignTabs.companyTabs,
      WorkspaceKind.individual || WorkspaceKind.family => [
        home,
        for (final s in sections)
          (TmsRoute.workspacePlan, label(s), s.icon, counts[s] ?? 0),
        if (kind == WorkspaceKind.family) chat,
        more,
      ],
      _ => [
        home,
        (
          TmsRoute.tasks,
          // Churches give assignments, as the web calls them.
          kind == WorkspaceKind.church
              ? 'navigation.assignments'
              : 'navigation.my_tasks',
          TmsIcons.checkSquare,
          0,
        ),
        chat,
        (TmsRoute.approvals, 'more.tools.review', TmsIcons.checkCircle, 0),
        more,
      ],
    };
    return DesignTabs(
      active: active,
      items: tabs,
      activeLabel: active == TmsRoute.workspacePlan && section != null
          ? label(section!)
          : null,
      onSelect: (tab) {
        if (tab.$1 != TmsRoute.workspacePlan) {
          tab.$1.open(context);
          return;
        }
        final next = sections.firstWhere((s) => label(s) == tab.$2);
        next.open(context, replace: true);
      },
    );
  }
}
