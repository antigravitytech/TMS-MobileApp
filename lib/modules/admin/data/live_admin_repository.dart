import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;

import '../../../core/network/api_response.dart';
import '../../../core/network/authorized_download.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/admin.dart';
import 'admin_repository.dart';

part 'live_routines.dart';
part 'live_onboarding.dart';
part 'live_people.dart';

typedef _Json = Map<String, dynamic>;

/// People, roles and settings over `/workspace`, routines over `/routine`.
class LiveAdminRepository
    with _LiveRoutines, _LiveOnboarding, _LivePeople
    implements AdminRepository {
  LiveAdminRepository(this._network, {this.workspace, this.me, this.download});

  @override
  final AuthorizedDownload? download;

  @override
  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// My user id, to mark my own row.
  final String? me;

  @override
  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  Future<T> _get<T>(String path, [Map<String, dynamic>? query]) async =>
      accountPayload(await _network.get<T>(path, queryParameters: query));

  @override
  Future<MemberRole> myRole() async {
    final body = await _get<_Json>('/workspace/my-role/$_ws/');
    return _parse(() => MemberRole.values.byName(body['role'] as String));
  }

  static String _name(_Json? user) => user == null
      ? ''
      : '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim();

  WorkspaceMember _member(_Json m) {
    final user = m['user'] as _Json;
    final name = _name(user);
    return WorkspaceMember(
      id: m['id'] as String,
      userId: user['id'] as String? ?? '',
      name: name.isEmpty ? user['email'] as String : name,
      email: user['email'] as String? ?? '',
      role: MemberRole.values.byName(m['role'] as String),
      status: m['status'] == 'suspended'
          ? MemberStatus.suspended
          : MemberStatus.active,
      jobTitle: m['job_title'] as String? ?? '',
      team: m['team_name'] as String? ?? '',
      reportsTo: _name(m['reports_to'] as _Json?),
      lastActive: DateTime.tryParse(m['last_active_at'] as String? ?? ''),
      me: user['id'] == me,
      photo: user['photo'] as String?,
    );
  }

  WorkspaceMember _invite(_Json i) {
    final name = '${i['first_name'] ?? ''} ${i['last_name'] ?? ''}'.trim();
    return WorkspaceMember(
      id: i['id'] as String,
      name: name.isEmpty ? i['email'] as String : name,
      email: i['email'] as String? ?? '',
      role: MemberRole.values.byName(i['role'] as String? ?? 'member'),
      status: MemberStatus.invited,
      jobTitle: i['job_title'] as String? ?? '',
      team: i['team_name'] as String? ?? '',
      reportsTo: i['reports_to_name'] as String? ?? '',
    );
  }

  @override
  Future<List<WorkspaceMember>> members() async {
    final body = await _get<Object>('/workspace/list-members/$_ws/', {
      'page_size': 100,
    });
    final members = await _withProfiles(
      _parse(() => [for (final m in _rows(body)) _member(m)]),
    );
    // Only owners and admins can read invites.
    final invites = await _network.get<Object>(
      '/workspace/list-invites/$_ws/',
      queryParameters: {'page_size': 100},
    );
    final data = invites.data;
    if (!invites.isSuccess || data == null) return members;
    return [...members, ..._parse(() => _rows(data).map(_invite))];
  }

  @override
  Future<WorkspaceMember> invite(MemberInvite invite) async {
    final body = accountPayload(
      await _network.post<_Json>(
        '/workspace/invite-member/$_ws/',
        data: {
          'email': invite.email,
          'role': invite.role.name,
          if (invite.firstName.isNotEmpty) 'first_name': invite.firstName,
          if (invite.lastName.isNotEmpty) 'last_name': invite.lastName,
          if (invite.jobTitle.isNotEmpty) 'job_title': invite.jobTitle,
        },
      ),
    );
    return _parse(() => _invite(body));
  }

  String _id(WorkspaceMember m) => Uri.encodeComponent(m.id);

  @override
  Future<WorkspaceMember> setRole(
    WorkspaceMember member,
    MemberRole role,
  ) async {
    if (member.invite) {
      accountPayload(
        await _network.patch<Object>(
          '/workspace/update-invite/$_ws/${_id(member)}/',
          data: {'role': role.name},
        ),
      );
    } else {
      accountPayload(
        await _network.patch<Object>(
          '/workspace/update-member-role/$_ws/${_id(member)}/',
          data: {'role': role.name},
        ),
      );
    }
    return member.copyWith(role: role);
  }

  @override
  Future<WorkspaceMember> setActive(WorkspaceMember member, bool active) async {
    accountPayload(
      await _network.patch<Object>(
        '/workspace/update-member-status/$_ws/${_id(member)}/',
        data: {'status': active ? 'active' : 'suspended'},
      ),
    );
    return member.copyWith(
      status: active ? MemberStatus.active : MemberStatus.suspended,
    );
  }

  @override
  Future<void> remove(WorkspaceMember member) async {
    accountPayload(
      await _network.delete<Object>(
        member.invite
            ? '/workspace/cancel-invite/$_ws/${_id(member)}/'
            : '/workspace/remove-member/$_ws/${_id(member)}/',
      ),
    );
  }

  @override
  Future<void> resendInvite(WorkspaceMember invite) async {
    accountPayload(
      await _network.post<Object>(
        '/workspace/resend-invite/$_ws/${_id(invite)}/',
      ),
    );
  }

  @override
  Future<List<RoutineTarget>> teams() async {
    final body = await _get<Object>('/team/list-teams/$_ws/', {
      'page_size': 100,
    });
    return _parse(
      () => [
        for (final t in _rows(body)) (t['id'] as String, t['name'] as String),
      ],
    );
  }

  @override
  Future<List<RoutineTarget>> people() async {
    final body = await _get<Object>('/workspace/list-members/$_ws/', {
      'status': 'active',
      'page_size': 100,
    });
    return _parse(
      () => [
        for (final m in _rows(body))
          ((m['user'] as _Json)['id'] as String, _name(m['user'] as _Json)),
      ],
    );
  }

  @override
  Future<List<OrgNode>> organogram() async {
    final body = await _get<Object>('/people/get-organogram/$_ws/');
    OrgNode node(_Json n) {
      final p = n['person'] as _Json;
      return OrgNode(
        id: p['id'] as String,
        name: _name(p),
        jobTitle: p['job_title'] as String? ?? '',
        photo: p['photo'] as String?,
        children: [
          for (final c in (n['children'] as List? ?? const []).cast<_Json>())
            node(c),
        ],
      );
    }

    return _parse(() => [for (final n in _rows(body)) node(n)]);
  }

  @override
  Future<WorkspaceSettings> settings() async {
    final w = await _get<_Json>('/workspace/get-workspace/$_ws/');
    return _parse(() {
      final game = w['gamification'] as _Json? ?? const {};
      return WorkspaceSettings(
        name: w['name'] as String? ?? '',
        logo: w['logo'] as String?,
        industry: w['industry'] as String? ?? '',
        timezone: w['timezone'] as String? ?? 'Africa/Lagos',
        start: w['working_hours_start'] as String? ?? '09:00',
        end: w['working_hours_end'] as String? ?? '17:00',
        days: {
          for (final d in w['working_days'] as List? ?? const []) d as String,
        },
        confidentialByDefault: w['default_task_visibility'] == 'confidential',
        points: game['points'] != false,
        badges: game['badges'] != false,
        board: game['board'] != false,
      );
    });
  }

  @override
  Future<WorkspaceSettings> rename(String name) async {
    accountPayload(
      await _network.put<Object>(
        '/workspace/update-workspace/$_ws/',
        data: {'name': name},
      ),
    );
    return settings();
  }

  @override
  Future<WorkspaceSettings> setLogo(String path, String fileName) async {
    accountPayload(
      await _network.post<Object>(
        '/workspace/set-logo/$_ws/',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(path, filename: fileName),
        }),
      ),
    );
    return settings();
  }

  @override
  Future<WorkspaceSettings> saveSettings(WorkspaceSettings s) async {
    accountPayload(
      await _network.put<Object>(
        '/workspace/update-settings/$_ws/',
        data: {
          if (s.industry.isNotEmpty) 'industry': s.industry,
          'timezone': s.timezone,
          'working_hours_start': s.start,
          'working_hours_end': s.end,
          'working_days': [
            for (final d in const [
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
              'Sun',
            ])
              if (s.days.contains(d)) d,
          ],
          'default_task_visibility': s.confidentialByDefault
              ? 'confidential'
              : 'public',
          'gamification': {
            'points': s.points,
            'badges': s.badges,
            'board': s.board,
          },
        },
      ),
    );
    return s;
  }
}

List<_Json> _rows(Object? body) => switch (body) {
  final List list => list.cast<_Json>(),
  final Map map => (map['items'] as List).cast<_Json>(),
  _ => throw const FormatException(),
};

T _parse<T>(T Function() read) {
  try {
    return read();
  } on TypeError {
    throw const AccountFailure(NetworkFailureType.invalidResponse);
  } on FormatException {
    throw const AccountFailure(NetworkFailureType.invalidResponse);
  } on ArgumentError {
    throw const AccountFailure(NetworkFailureType.invalidResponse);
  }
}
