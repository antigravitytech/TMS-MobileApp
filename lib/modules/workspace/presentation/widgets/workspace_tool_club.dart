part of '../workspace_tools.dart';

/// Club's More, as the web sidebar lists it: the club sections,
/// then work and people tools. Home, My tasks, Chat and Review are tabs.
/// Projects, Attendance and Members take the club's words from the
/// workspace vocabulary.
const _club = <(String, List<_Tool>)>[
  (
    'more.tools.club',
    [
      (
        'workspaces.sections.sessions.title',
        TmsIcons.calendar,
        DesignColor.blue,
        WorkspaceSection.sessions,
      ),
      (
        'workspaces.sections.fees.title',
        TmsIcons.card,
        DesignColor.teal,
        WorkspaceSection.fees,
      ),
      (
        'workspaces.sections.attendance.title',
        TmsIcons.people,
        DesignColor.purple,
        WorkspaceSection.attendance,
      ),
      (
        'workspaces.sections.notices.title',
        TmsIcons.announcement,
        DesignColor.amber,
        WorkspaceSection.notices,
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
