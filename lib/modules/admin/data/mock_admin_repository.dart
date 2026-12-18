import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/network/api_response.dart';
import '../../authentication/domain/account.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/admin.dart';
import 'admin_repository.dart';
import 'mock_admin_seed.dart';

part 'mock_onboarding.dart';

/// One workspace's preview data.
class MockAdminData {
  MockAdminData(this.members, this.routines, this.settings);
  final List<WorkspaceMember> members;
  final List<Routine> routines;
  WorkspaceSettings settings;
  var next = 100;
  final joinRequests = <JoinRequest>[
    (
      membershipId: 'jr-1',
      name: 'Bola Ade',
      email: 'bola.ade@gmail.com',
      jobTitle: 'Accountant',
      verified: true,
      photo: null,
    ),
    (
      membershipId: 'jr-2',
      name: 'Kunle Ojo',
      email: 'kunle.ojo@yahoo.com',
      jobTitle: '',
      verified: false,
      photo: null,
    ),
  ];
  SignupLink signupLink = (enabled: false, url: '');
}

class MockAdminStore {
  final _byScope = <String, MockAdminData>{};
  MockAdminData of(String scope, MockAdminData Function() seed) =>
      _byScope.putIfAbsent(scope, seed);
}

/// Members, routines and settings kept in memory per workspace. Makes no
/// network requests.
class MockAdminRepository with _MockOnboarding implements AdminRepository {
  MockAdminRepository(this._store, {this.space, required this.me});

  final MockAdminStore _store;
  final LocalWorkspace? space;
  final String me;

  @override
  MockAdminData get _data => _store.of(
    space?.id ?? 'business',
    () => space == null || space!.kind == WorkspaceKind.business
        ? businessSeed(me)
        : localSeed(space!, me),
  );

  int _index(List<Object> list, bool Function(dynamic) test) {
    final i = list.indexWhere(test);
    if (i < 0) throw StateError('Not found');
    return i;
  }

  @override
  Future<MemberRole> myRole() async => _data.members
      .firstWhere((m) => m.me, orElse: () => _data.members.first)
      .role;

  @override
  Future<List<WorkspaceMember>> members() async => List.of(_data.members);

  @override
  Future<WorkspaceMember> invite(MemberInvite invite) async {
    final name = '${invite.firstName} ${invite.lastName}'.trim();
    final member = WorkspaceMember(
      id: 'm${_data.next++}',
      name: name.isEmpty ? invite.email : name,
      email: invite.email,
      role: invite.role,
      status: MemberStatus.invited,
      jobTitle: invite.jobTitle,
    );
    _data.members.add(member);
    return member;
  }

  /// Applies [change] to the stored member, so edits made from an older
  /// copy keep earlier changes.
  WorkspaceMember _update(
    WorkspaceMember member,
    WorkspaceMember Function(WorkspaceMember) change,
  ) {
    final list = _data.members;
    final i = _index(list, (m) => m.id == member.id);
    return list[i] = change(list[i]);
  }

  @override
  Future<WorkspaceMember> setRole(
    WorkspaceMember member,
    MemberRole role,
  ) async => _update(member, (m) => m.copyWith(role: role));

  @override
  Future<WorkspaceMember> setActive(
    WorkspaceMember member,
    bool active,
  ) async => _update(
    member,
    (m) => m.copyWith(
      status: active ? MemberStatus.active : MemberStatus.suspended,
    ),
  );

  @override
  Future<void> remove(WorkspaceMember member) async =>
      _data.members.removeWhere((m) => m.id == member.id);

  @override
  Future<void> resendInvite(WorkspaceMember invite) async {}

  @override
  Future<WorkspaceMember> updatePerson(
    WorkspaceMember member,
    PersonEdit edit,
  ) async {
    final manager = _data.members
        .where((m) => m.personId == edit.reportsToId)
        .firstOrNull;
    return _update(
      member,
      (m) => m.copyWith(
        name: '${edit.firstName} ${edit.lastName}'.trim(),
        jobTitle: edit.jobTitle,
        phone: edit.phone,
        location: edit.location,
        // Preview teams are named by their id.
        team: edit.teamId ?? '',
        teamId: edit.teamId ?? '',
        reportsTo: manager?.name ?? '',
        reportsToId: manager?.personId ?? '',
      ),
    );
  }

  @override
  Future<List<Routine>> routines() async => List.of(_data.routines);

  @override
  Future<List<RoutineDue>> myRoutineDates() async {
    final now = DateTime.now();
    return [
      for (final r in _data.routines)
        if (r.active)
          for (final at in routineDates(r, now))
            (
              routineId: r.id,
              title: r.title,
              kind: r.kind,
              at: at,
              overdue: false,
            ),
    ];
  }

  @override
  Future<Routine> saveRoutine(Routine routine) async {
    final list = _data.routines;
    final people = switch (routine.scope) {
      RoutineScope.person => 1,
      RoutineScope.team => 3,
      RoutineScope.all =>
        _data.members.where((m) => m.status == MemberStatus.active).length,
    };
    if (routine.id.isEmpty) {
      final saved = routine
          .withId('r${_data.next++}')
          .copyWith(memberCount: people);
      list.add(saved);
      return saved;
    }
    final saved = routine.copyWith(memberCount: people);
    list[_index(list, (r) => r.id == routine.id)] = saved;
    return saved;
  }

  @override
  Future<Routine> setRoutineActive(Routine routine, bool active) async {
    final list = _data.routines;
    final saved = routine.copyWith(active: active);
    list[_index(list, (r) => r.id == routine.id)] = saved;
    return saved;
  }

  @override
  Future<void> deleteRoutine(Routine routine) async =>
      _data.routines.removeWhere((r) => r.id == routine.id);

  @override
  Future<RoutineLogs> routineLogs(Routine routine) async {
    final now = DateTime.now();
    final dates = <DateTime>[];
    for (var d = 1; dates.length < 6; d++) {
      final day = DateTime(now.year, now.month, now.day - d);
      final weekend = day.weekday >= DateTime.saturday;
      if (routine.frequency == RoutineFrequency.weekdays && weekend) continue;
      dates.add(day);
    }
    final people = _data.members
        .where((m) => m.status == MemberStatus.active)
        .take(routine.memberCount.clamp(1, 8))
        .toList();
    return RoutineLogs(dates.reversed.toList(), [
      for (final (i, person) in people.indexed)
        (
          name: person.name,
          photo: null,
          cells: [
            for (var d = 0; d < dates.length; d++)
              switch ((i + d) % 5) {
                0 => RoutineCell.missing,
                1 => RoutineCell.late,
                2 => RoutineCell.waiting,
                _ =>
                  routine.managerReview
                      ? RoutineCell.reviewed
                      : RoutineCell.logged,
              },
          ],
        ),
    ]);
  }

  @override
  Future<List<RoutineTarget>> teams() async => {
    for (final m in _data.members)
      if (m.team.isNotEmpty) m.team: m.team,
  }.entries.map((e) => (e.key, e.value)).toList();

  @override
  Future<List<RoutineTarget>> people() async => [
    for (final m in _data.members)
      if (m.status == MemberStatus.active) (m.id, m.name),
  ];

  @override
  Future<List<OrgNode>> organogram() async {
    final people = _data.members
        .where((m) => m.status == MemberStatus.active)
        .toList();
    final names = {for (final m in people) m.name};
    OrgNode node(WorkspaceMember m) => OrgNode(
      id: m.id,
      name: m.name,
      jobTitle: m.jobTitle,
      children: [
        for (final r in people)
          if (r.reportsTo == m.name && r.id != m.id) node(r),
      ],
    );
    return [
      for (final m in people)
        if (!names.contains(m.reportsTo)) node(m),
    ];
  }

  @override
  Future<WorkspaceSettings> settings() async => _data.settings;

  @override
  Future<WorkspaceSettings> saveSettings(WorkspaceSettings settings) async =>
      _data.settings = settings;

  @override
  Future<WorkspaceSettings> rename(String name) async =>
      _data.settings = _data.settings.copyWith(name: name);

  @override
  Future<WorkspaceSettings> setLogo(String path, String fileName) async =>
      _data.settings = _data.settings.copyWith(logo: () => path);
}
