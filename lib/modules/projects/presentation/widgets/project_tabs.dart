import '../../application/project_detail_controller.dart' show ProjectSection;
import '../../domain/project_detail.dart';

/// A part of the project page. The catalog names each under `project.tab.`.
enum ProjectTab {
  work,
  overview,
  plan,
  people,
  money,
  dates,
  files,
  reports,
  command,
  commercials,
  governance,
  analytics,

  /// Opened from the project's menu, at any level.
  automations,
  close,
}

/// A project opens on its tasks at every level; people and files are
/// always there.
List<ProjectTab> modeTabs(String mode) => switch (mode) {
  'Advanced' => const [
    ProjectTab.work,
    ProjectTab.command,
    ProjectTab.plan,
    ProjectTab.people,
    ProjectTab.commercials,
    ProjectTab.governance,
    ProjectTab.analytics,
    ProjectTab.files,
  ],
  'Intermediate' => const [
    ProjectTab.work,
    ProjectTab.overview,
    ProjectTab.plan,
    ProjectTab.people,
    ProjectTab.money,
    ProjectTab.files,
    ProjectTab.reports,
  ],
  _ => const [
    ProjectTab.work,
    ProjectTab.overview,
    ProjectTab.people,
    ProjectTab.dates,
    ProjectTab.files,
  ],
};

/// The tabs [p] shows me: money only to who may see it.
List<ProjectTab> projectTabs(ProjectDetail p) => [
  for (final tab in modeTabs(p.plan.mode))
    if (p.can.seeMoney ||
        (tab != ProjectTab.money && tab != ProjectTab.commercials))
      tab,
];

ProjectTab? sectionTab(ProjectSection? section) => switch (section) {
  ProjectSection.work => ProjectTab.work,
  ProjectSection.files => ProjectTab.files,
  ProjectSection.people => ProjectTab.people,
  null => null,
};

/// The tab with the weekly report at this level.
ProjectTab reportTab(String mode) => switch (mode) {
  'Advanced' => ProjectTab.analytics,
  'Intermediate' => ProjectTab.reports,
  _ => ProjectTab.overview,
};
