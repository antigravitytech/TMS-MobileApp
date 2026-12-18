import '../../workspace/domain/local_workspace.dart';

/// Someone a chore can go to. Only app users ([userId] set) can earn
/// points; household people from the workspace setup are names only.
class ChorePerson {
  const ChorePerson(
    this.name, {
    this.userId,
    this.kid = false,
    this.earns = false,
    this.photo,
  });
  final String name;

  /// Profile photo URL, for people with an account who set one.
  final String? photo;

  /// The app user, when this person has an account.
  final String? userId;

  /// Children get points on their chores by default.
  final bool kid;

  /// Whether points can be awarded to them.
  final bool earns;

  /// The preview's children, who earn points without accounts.
  static const previewKids = {'Tobi', 'Ada'};
}

/// The chores page: the chores, who they can go to, and points so far.
class ChoresBoard {
  const ChoresBoard({
    required this.chores,
    required this.people,
    required this.points,
    this.canAward = true,
  });

  /// Newest additions first.
  final List<WorkspaceRecord> chores;
  final List<ChorePerson> people;

  /// Points to spend, by person name.
  final Map<String, int> points;

  /// Whether I can award points. Live, only owners and admins (the
  /// parents) do.
  final bool canAward;

  ChorePerson? person(String name) =>
      people.where((p) => p.name == name).firstOrNull;

  /// Whose points the page highlights: the first child, else the first
  /// person who earns.
  ChorePerson? get star =>
      people.where((p) => p.kid && p.earns).firstOrNull ??
      people.where((p) => p.earns).firstOrNull;

  ChoresBoard copyWith({
    List<WorkspaceRecord>? chores,
    Map<String, int>? points,
  }) => ChoresBoard(
    chores: chores ?? this.chores,
    people: people,
    points: points ?? this.points,
    canAward: canAward,
  );
}
