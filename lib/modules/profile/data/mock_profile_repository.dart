part of 'profile_repository.dart';

/// The reference profile, kept in the preview so other screens agree.
class MockProfileRepository implements ProfileRepository {
  const MockProfileRepository(this._preview);

  final WorkspacePreview _preview;

  static const _statuses = {
    'profile.available': Presence.available,
    'profile.in_a_meeting': Presence.meeting,
    'profile.focusing': Presence.focusing,
    'profile.out_of_office': Presence.away,
  };

  @override
  Future<ProfileSummary> summary() async => ProfileSummary(
    firstName: _preview.firstName,
    lastName: _preview.lastName,
    jobTitle: _preview.jobTitle,
    department: 'Engineering',
    presence: _statuses[_preview.status] ?? Presence.away,
    role: 'member',
    lineManager: true,
    projectManager: true,
    teamLead: true,
    reportsTo: const ProfilePerson(id: '', name: 'Ibrahim Musa'),
    directReports: const [
      ProfilePerson(id: '', name: 'Tunde Bakare'),
      ProfilePerson(id: '', name: 'Amaka Eze'),
      ProfilePerson(id: '', name: 'David Musa'),
      ProfilePerson(id: '', name: 'Sade Johnson'),
    ],
    directReportCount: 4,
    team: 'Tech Team',
    points: 640,
    level: 2,
    streak: 4,
    bestStreak: 11,
    earned: const {Badge.firstTime, Badge.weekStreak, Badge.early},
  );

  @override
  Future<List<StreakDay>> streakHistory() async {
    final start = profileCalendarDay(
      DateTime.now(),
    ).subtract(const Duration(days: 104));
    final counts = List<int>.filled(105, 0);
    var seed = 11;
    for (var i = 0; i < counts.length; i++) {
      seed = (seed * 9301 + 49297) % 233280;
      final sample = seed / 233280;
      counts[(i % 15) * 7 + i ~/ 15] = i >= 101
          ? 0
          : i % 15 > 11
          ? (sample > .3 ? 3 : 2)
          : sample > .75
          ? 3
          : sample > .45
          ? 2
          : sample > .2
          ? 1
          : 0;
    }
    return [
      for (final (index, count) in counts.indexed)
        (date: start.add(Duration(days: index)), count: count),
    ];
  }

  @override
  Future<Presence> presence() async =>
      _statuses[_preview.status] ?? Presence.away;

  @override
  Future<Presence> setPresence(Presence presence) async {
    _preview.setStatus(
      _statuses.entries.firstWhere((e) => e.value == presence).key,
    );
    return presence;
  }
}
