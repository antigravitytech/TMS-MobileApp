class TeamItem {
  const TeamItem({
    required this.id,
    required this.name,
    required this.lead,
    required this.color,
    required this.memberCount,
    this.progress = 0,
    this.preview = const [],
    this.previewPhotos = const [],
  });
  final String id, name, lead;

  /// `#rrggbb`.
  final String color;
  final int memberCount;

  /// Percent of team tasks completed in the last seven days.
  final int progress;

  /// A few members' names for the card's avatars.
  final List<String> preview;

  /// Their profile photos, in the same order; null where there's none.
  final List<String?> previewPhotos;
}

class TeamMember {
  const TeamMember({
    required this.userId,
    required this.name,
    required this.lead,
    this.title = '',
    this.open = 0,
    this.membershipId = '',
    this.laneId,
    this.photo,
  });
  final String userId, name, title, membershipId;

  /// Their profile photo, when they have one.
  final String? photo;
  final bool lead;

  /// Tasks in progress.
  final int open;

  /// The lane this member is shown in, or null for none.
  final String? laneId;

  TeamMember withLane(String? lane) => TeamMember(
    userId: userId,
    name: name,
    lead: lead,
    title: title,
    open: open,
    membershipId: membershipId,
    laneId: lane,
    photo: photo,
  );
}

/// A team role shown as a group on the team page, such as Frontend.
typedef TeamLane = ({String id, String name});

/// The team's delivery figures.
class TeamStats {
  const TeamStats({
    this.completedMonth = 0,
    this.onTime = 0,
    this.firstTime = 0,
    this.reworkRounds = 0,
  });
  final int completedMonth;

  /// Percentages, and the average review rounds per task.
  final double onTime, firstTime, reworkRounds;
}

/// One team with its members and lanes, for the team page.
class TeamDetail {
  const TeamDetail({
    required this.id,
    required this.name,
    required this.color,
    required this.leadId,
    required this.leadName,
    required this.members,
    this.description = '',
    this.lanes = const [],
    this.stats = const TeamStats(),
  });
  final String id, name, color, leadId, leadName, description;
  final List<TeamMember> members;
  final List<TeamLane> lanes;
  final TeamStats stats;

  TeamDetail withMembers(List<TeamMember> next) => TeamDetail(
    id: id,
    name: name,
    color: color,
    leadId: leadId,
    leadName: leadName,
    members: next,
    description: description,
    lanes: lanes,
    stats: stats,
  );
}

/// A routine the team reports on.
class TeamRoutine {
  const TeamRoutine({
    required this.id,
    required this.title,
    required this.frequency,
    this.dueTime = '',
    this.active = true,
    this.completion = 0,
  });
  final String id, title;

  /// `daily`, `weekdays`, `weekly` or `monthly`, and `HH:MM`.
  final String frequency, dueTime;
  final bool active;

  /// Percent of reports handed in.
  final double completion;
}

/// A file attached to one of the team's tasks.
class TeamFile {
  const TeamFile({
    required this.id,
    required this.name,
    required this.uploader,
    required this.at,
    this.taskId,
  });
  final String id, name, uploader;
  final DateTime at;
  final String? taskId;
}

/// The teams screen: the workspace's name and its teams.
class TeamDirectory {
  const TeamDirectory(this.workspace, this.teams);
  final String workspace;
  final List<TeamItem> teams;
}

/// Someone picked for a new team: their user id and name.
typedef TeamPerson = ({String id, String name});

/// "New team", as on the web: a name, the lead (who approves team tasks),
/// members, and lanes such as Frontend or QA.
typedef TeamDraft = ({
  String name,
  TeamPerson? lead,
  List<TeamPerson> members,
  List<String> lanes,
});

/// Why a new team can't be saved yet.
enum TeamInputError implements Exception { name }

/// The draft as it is sent: a trimmed name, and lanes trimmed, without
/// blanks or repeats. Throws [TeamInputError.name] without a name.
TeamDraft validTeamDraft(TeamDraft draft) {
  final name = draft.name.trim();
  if (name.isEmpty) throw TeamInputError.name;
  final lanes = <String>[];
  for (final lane in draft.lanes.map((l) => l.trim())) {
    if (lane.isNotEmpty &&
        !lanes.any((l) => l.toLowerCase() == lane.toLowerCase())) {
      lanes.add(lane);
    }
  }
  return (
    name: name,
    lead: draft.lead,
    members: {for (final m in draft.members) m.id: m}.values.toList(),
    lanes: lanes,
  );
}
