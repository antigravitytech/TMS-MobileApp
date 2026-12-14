part of '../workspace_tools.dart';

/// Committee's More, as the web sidebar lists it: the committee sections,
/// then work and people tools. Home, My tasks, Chat and Review are tabs.
/// Projects, Attendance and Members take the committee's words from the
/// workspace vocabulary.
const _committee = <(String, List<_Tool>)>[
  (
    'more.tools.committee',
    [
      (
        'workspaces.sections.meetings.title',
        TmsIcons.calendar,
        DesignColor.purple,
        WorkspaceSection.meetings,
      ),
      (
        'workspaces.sections.actions.title',
        TmsIcons.check,
        DesignColor.teal,
        WorkspaceSection.actions,
      ),
      (
        'workspaces.sections.minutes.title',
        TmsIcons.file,
        DesignColor.blue,
        WorkspaceSection.minutes,
      ),
      (
        'workspaces.sections.decisions.title',
        TmsIcons.barChart,
        DesignColor.amber,
        WorkspaceSection.decisions,
      ),
    ],
  ),
  (
    'more.tools.work',
    [
      (
        'more.tools.projects',
        TmsIcons.work,
        DesignColor.purple,
        TmsRoute.projects,
      ),
      (
        'more.tools.attendance',
        TmsIcons.clock,
        DesignColor.green,
        TmsRoute.attendance,
      ),
      (
        'more.tools.calendar',
        TmsIcons.calendar,
        DesignColor.teal,
        TmsRoute.calendar,
      ),
      (
        'more.tools.journal',
        TmsIcons.note,
        DesignColor.purple,
        TmsRoute.journal,
      ),
      (
        'more.tools.reports',
        TmsIcons.report,
        DesignColor.teal,
        TmsRoute.reports,
      ),
      (
        'more.tools.performance',
        TmsIcons.insights,
        DesignColor.amber,
        TmsRoute.performance,
      ),
      ('more.tools.files', TmsIcons.folder, DesignColor.blue, TmsRoute.files),
    ],
  ),
  (
    'more.tools.people',
    [
      (
        'more.tools.birthdays',
        TmsIcons.birthday,
        DesignColor.rose,
        TmsRoute.birthdays,
      ),
      (
        'more.tools.visitors',
        TmsIcons.badge,
        DesignColor.amber,
        TmsRoute.visitors,
      ),
      ('more.tools.teams', TmsIcons.groups, DesignColor.teal, TmsRoute.teams),
    ],
  ),
];
