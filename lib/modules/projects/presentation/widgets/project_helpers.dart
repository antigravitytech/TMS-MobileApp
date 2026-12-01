part of '../project_detail_screen.dart';

/// Each mode's tabs, as in the web app.
List<_Tab> _tabsFor(String mode) => switch (mode) {
  'Advanced' => const [
    _Tab.command,
    _Tab.delivery,
    _Tab.resources,
    _Tab.commercials,
    _Tab.governance,
    _Tab.analytics,
    _Tab.files,
  ],
  'Intermediate' => const [
    _Tab.overview,
    _Tab.work,
    _Tab.plan,
    _Tab.people,
    _Tab.money,
    _Tab.reports,
    _Tab.files,
  ],
  _ => const [_Tab.overview, _Tab.work, _Tab.dates, _Tab.files, _Tab.people],
};

/// The tab that holds [section] among [tabs], if any.
_Tab? _tabFor(ProjectSection? section, List<_Tab> tabs) => switch (section) {
  ProjectSection.work => [
    _Tab.work,
    _Tab.delivery,
  ].where(tabs.contains).firstOrNull,
  ProjectSection.files => tabs.contains(_Tab.files) ? _Tab.files : null,
  ProjectSection.people => [
    _Tab.people,
    _Tab.resources,
  ].where(tabs.contains).firstOrNull,
  null => null,
};

String naira(BuildContext context, double amount) => NumberFormat.currency(
  locale: context.locale.toString(),
  symbol: '₦',
  decimalDigits: 0,
).format(amount);

/// Saves a plan change and shows [toast], or the failure.
Future<void> saveProjectChange(
  BuildContext context,
  WidgetRef ref,
  ProjectDetail p,
  ProjectDetail Function(ProjectDetail, DateTime) edit,
  String toast,
) async {
  try {
    await ref.read(projectDetailProvider(p.id).notifier).edit(edit);
    if (context.mounted) designToast(context, toast);
  } catch (error) {
    if (context.mounted) projectError(context, error);
  }
}

Color healthColor(BuildContext context, HealthLevel level) => switch (level) {
  HealthLevel.green => DesignColor.green,
  HealthLevel.amber => DesignColor.amber,
  HealthLevel.red => DesignColor.red,
  HealthLevel.na => context.muted,
};

String projectDay(BuildContext context, DateTime day) =>
    DateFormat('d MMM y', context.locale.toString()).format(day);

/// Shows a failed change; a conflict means the plan was reloaded.
void projectError(BuildContext context, Object error) => designToast(
  context,
  error is AccountFailure && error.type == NetworkFailureType.conflict
      ? context.tr('project.conflict')
      : taskErrorMessage(context, error),
);
