import 'project_health.dart' show HealthReason;
import 'work_calendar.dart';

enum ProjectHealth {
  offTrack('off_track'),
  atRisk('at_risk'),
  onTrack('on_track'),

  /// No work or dates to judge yet.
  notAssessed('not_assessed'),

  /// Nobody has touched the plan for too long to trust it.
  needsUpdate('needs_update'),

  /// Closed with everything accepted.
  complete('complete'),

  /// Closed with work still open.
  closed('closed');

  const ProjectHealth(this.code);
  final String code;
  static ProjectHealth parse(String code) =>
      values.firstWhere((h) => h.code == code, orElse: () => onTrack);
}

/// The next milestone a project has promised.
class ProjectMilestone {
  const ProjectMilestone(this.name, this.due, {this.forecast});
  final String name;
  final DateTime due;

  /// When it's now expected, when the plan has a forecast.
  final DateTime? forecast;

  /// Working days it is past [due]; 0 when not late.
  int workingDaysLate(DateTime today) => workingDaysBetween(due, today);
}

class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.name,
    required this.health,
    required this.owner,
    this.mode,
    this.progress = 0,
    this.accepted = 0,
    this.milestone,
    this.draft = false,
    this.migrated = false,
    this.reason,
    this.ownerId = '',
    this.outcome = '',
    this.color = '',
    this.createdAt,
    this.updatedAt,
    this.ownerPhoto,
  });
  final String id, name, owner, ownerId;

  /// The owner's profile photo, when they have one.
  final String? ownerPhoto;

  /// What it will deliver, from its plan, else its description.
  final String outcome;

  /// A `#rrggbb` colour; empty when the project has none.
  final String color;
  final ProjectHealth health;
  final DateTime? createdAt, updatedAt;

  /// Still being set up; the web marks it Draft.
  final bool draft;

  /// Its plan was made from a project that had none.
  final bool migrated;

  /// Why [health] is what it is, when there's something to say.
  final HealthReason? reason;

  /// The plan's mode (`Simple`, `Intermediate`, `Advanced`) when known.
  final String? mode;

  /// Percent of tasks done, and of deliverables accepted.
  final int progress, accepted;
  final ProjectMilestone? milestone;
}

/// What the Projects list asks the server for. Null leaves a filter out.
typedef ProjectFilter = ({
  bool mine,
  String? teamId,
  String? ownerId,
  bool? confidential,
});

const ProjectFilter allProjects = (
  mine: false,
  teamId: null,
  ownerId: null,
  confidential: null,
);

/// Someone joining a new project, with the role and title they'll have.
typedef NewProjectMember = ({String id, String role, String title});

/// Someone to invite by email.
typedef NewProjectInvite = ({String email, String role});

/// Everything the New project wizard sends: the project, then its plan.
class NewProjectRequest {
  const NewProjectRequest({
    required this.name,
    required this.ownerId,
    required this.start,
    required this.target,
    required this.plan,
    this.description = '',
    this.memberIds = const [],
    this.members = const [],
    this.invites = const [],
    this.alternateId,
    this.color,
    this.confidential = false,
    this.approvalPolicy = 'pm_alt',
  });

  final String name, description, ownerId;

  /// Who approves finished work: `pm`, `pm_alt` or `any`. The web starts
  /// projects with `pm_alt` and gigs with `pm`.
  final String approvalPolicy;
  final List<String> memberIds;

  /// The whole team with roles and titles, when the wizard chose them.
  final List<NewProjectMember> members;
  final List<NewProjectInvite> invites;

  /// A second manager, who stands in for the owner.
  final String? alternateId, color;

  /// Only its team can see it.
  final bool confidential;
  final DateTime start, target;

  /// The plan in the API's shape, saved as the project's first version.
  final Map<String, dynamic> plan;
}

/// A project was created, but its plan couldn't be published. The plan may
/// be saved as a draft, ready to publish from the project page.
class ProjectNotPublished implements Exception {
  const ProjectNotPublished(this.project, this.cause);
  final ProjectItem project;
  final Object cause;
}
