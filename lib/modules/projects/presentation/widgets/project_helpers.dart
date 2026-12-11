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
void projectError(BuildContext context, Object error) =>
    designToast(context, projectErrorText(context, error));

/// What went wrong with a change, for a toast or an inline message.
String projectErrorText(BuildContext context, Object error) =>
    error is AccountFailure && error.type == NetworkFailureType.conflict
    ? context.tr('project.conflict')
    : taskErrorMessage(context, error);

/// Asks which mode the project should run in, with [current] ticked.
Future<String?> _pickMode(BuildContext context, String current) =>
    designSheet<String>(
      context,
      title: context.tr('project.mode.title'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(context.tr('project.mode.body')),
          DesignSection(
            children: [
              for (final m in const ['Simple', 'Intermediate', 'Advanced'])
                DesignTile(
                  title: context.tr('project.mode.$m'),
                  subtitle: context.tr('project.mode.${m}_hint'),
                  trailing: m == current
                      ? const Icon(TmsIcons.check, color: DesignColor.purple)
                      : null,
                  onTap: () => Navigator.pop(sheet, m),
                ),
            ],
          ),
        ],
      ),
    );

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      border: Border.all(color: color.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(TmsIcons.warning, size: 18, color: color),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
      ],
    ),
  );
}
