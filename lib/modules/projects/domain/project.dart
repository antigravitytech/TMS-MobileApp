enum ProjectHealth {
  offTrack('off_track'),
  atRisk('at_risk'),
  onTrack('on_track');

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

  /// Working days (Monday to Friday) it is past [due]; 0 when not late.
  int workingDaysLate(DateTime today) {
    var day = DateTime(due.year, due.month, due.day);
    final end = DateTime(today.year, today.month, today.day);
    var late = 0;
    while (day.isBefore(end)) {
      day = day.add(const Duration(days: 1));
      if (day.weekday <= DateTime.friday) late++;
    }
    return late;
  }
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
  });
  final String id, name, owner;
  final ProjectHealth health;

  /// The plan's mode (`Simple`, `Intermediate`, `Advanced`) when known.
  final String? mode;

  /// Percent of tasks done, and of finished tasks accepted first time.
  final int progress, accepted;
  final ProjectMilestone? milestone;
}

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
    this.draft = false,
    this.approvalPolicy = 'pm_alt',
  });

  final String name, description, ownerId;

  /// Who approves finished work: `pm`, `pm_alt` or `any`. The web starts
  /// projects with `pm_alt` and gigs with `pm`.
  final String approvalPolicy;
  final List<String> memberIds;
  final DateTime start, target;

  /// The plan in the API's shape, saved as the project's first version.
  final Map<String, dynamic> plan;

  /// Saved to finish later instead of published.
  final bool draft;
}
