import '../../workspace/domain/workspace_kind.dart';

/// Sections whose screens use the API, by workspace kind; the rest stay
/// closed in live mode until they are integrated.
const liveWorkspaceSections = {
  WorkspaceKind.alumni: {
    WorkspaceSection.dues,
    WorkspaceSection.committees,
    WorkspaceSection.poll,
    WorkspaceSection.notices,
    WorkspaceSection.directory,
  },
  WorkspaceKind.event: {
    WorkspaceSection.guests,
    WorkspaceSection.seating,
    WorkspaceSection.vendors,
    WorkspaceSection.programme,
    WorkspaceSection.prep,
    WorkspaceSection.notices,
  },
  WorkspaceKind.church: {
    WorkspaceSection.services,
    WorkspaceSection.giving,
    WorkspaceSection.units,
    WorkspaceSection.prayers,
    WorkspaceSection.firstTimers,
    WorkspaceSection.notices,
  },
  WorkspaceKind.estate: {
    WorkspaceSection.levies,
    WorkspaceSection.passes,
    WorkspaceSection.issues,
    WorkspaceSection.notices,
    WorkspaceSection.poll,
  },
  WorkspaceKind.club: {
    WorkspaceSection.sessions,
    WorkspaceSection.fees,
    WorkspaceSection.attendance,
    WorkspaceSection.notices,
  },
  WorkspaceKind.committee: {
    WorkspaceSection.meetings,
    WorkspaceSection.actions,
    WorkspaceSection.minutes,
    WorkspaceSection.decisions,
  },
  WorkspaceKind.family: {
    WorkspaceSection.plans,
    WorkspaceSection.shopping,
    WorkspaceSection.bills,
    WorkspaceSection.chores,
    WorkspaceSection.school,
    WorkspaceSection.errands,
    WorkspaceSection.visitors,
    WorkspaceSection.household,
    WorkspaceSection.rewards,
  },
  WorkspaceKind.individual: {
    WorkspaceSection.gigs,
    WorkspaceSection.time,
    WorkspaceSection.invoices,
    WorkspaceSection.clients,
    WorkspaceSection.proposals,
    WorkspaceSection.tasks,
  },
};
