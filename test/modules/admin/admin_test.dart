import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/admin/data/live_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/mock_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

void main() {
  group('validation', () {
    const members = [
      WorkspaceMember(
        id: 'm1',
        name: 'Tunde',
        email: 'tunde@acme.co',
        role: MemberRole.member,
        status: MemberStatus.active,
      ),
    ];
    MemberInvite invite(String email) => (
      firstName: '',
      lastName: '',
      email: email,
      jobTitle: '',
      role: MemberRole.member,
    );

    test('invites need a new, valid email', () {
      expect(inviteError(invite('nope'), members), 'admin.invite.bad_email');
      expect(
        inviteError(invite('TUNDE@acme.co'), members),
        'admin.invite.already',
      );
      expect(inviteError(invite('ada@acme.co'), members), isNull);
    });

    test('routines need a title, a target and a required question', () {
      expect(
        routineError(const Routine(title: ' ')),
        'admin.routines.need_title',
      );
      expect(
        routineError(const Routine(title: 'Daily', scope: RoutineScope.team)),
        'admin.routines.pick_team',
      );
      expect(
        routineError(
          const Routine(
            title: 'Daily',
            fields: [RoutineField(label: 'Notes', required: false)],
          ),
        ),
        'admin.routines.questions_hint',
      );
      expect(
        routineError(const Routine(title: 'Bins', kind: RoutineKind.task)),
        isNull,
      );
    });
  });

  test('profile edits need a first name; unmapped skips admins', () {
    expect(
      () => validPersonEdit((
        firstName: ' ',
        lastName: '',
        jobTitle: '',
        phone: '',
        location: '',
        teamId: '',
        reportsToId: null,
      )),
      throwsA(PersonEditError.firstName),
    );
    const member = WorkspaceMember(
      id: 'm1',
      name: 'Tunde',
      email: 't@acme.co',
      role: MemberRole.member,
      status: MemberStatus.active,
    );
    expect(member.unmapped, isTrue);
    expect(member.copyWith(reportsTo: 'Chioma').unmapped, isFalse);
    expect(member.copyWith(role: MemberRole.admin).unmapped, isFalse);
    expect(member.copyWith(status: MemberStatus.invited).unmapped, isFalse);
  });

  test('mock admin saves a profile, team and manager', () async {
    final repository = MockAdminRepository(MockAdminStore(), me: 'Me');
    final members = await repository.members();
    final tunde = members.firstWhere((m) => m.name == 'Tunde Bakare');
    final boss = members.firstWhere((m) => m.id != tunde.id && !m.invite);
    final saved = await repository.updatePerson(tunde, (
      firstName: 'Tunde',
      lastName: 'B.',
      jobTitle: 'Treasurer',
      phone: '0803',
      location: 'Abuja',
      teamId: 'Compliance',
      reportsToId: boss.personId,
    ));
    expect(saved.name, 'Tunde B.');
    expect(saved.team, 'Compliance');
    expect(saved.reportsTo, boss.name);
    final again = await repository.members();
    expect(again.firstWhere((m) => m.id == tunde.id).location, 'Abuja');
  });

  test('mock admin keeps edits per workspace', () async {
    final store = MockAdminStore();
    final repository = MockAdminRepository(store, me: 'Chioma Okafor');
    expect(await repository.myRole(), MemberRole.admin);
    final members = await repository.members();
    expect(members, hasLength(8));
    expect(members.where((m) => m.invite).single.name, 'Zainab Bello');

    final tunde = members.firstWhere((m) => m.name == 'Tunde Bakare');
    await repository.setRole(tunde, MemberRole.admin);
    await repository.setActive(tunde, false);
    final ada = await repository.invite((
      firstName: 'Ada',
      lastName: 'Obi',
      email: 'ada@acmegroup.com',
      jobTitle: 'Analyst',
      role: MemberRole.member,
    ));
    expect(ada.status, MemberStatus.invited);

    final again = MockAdminRepository(store, me: 'Chioma Okafor');
    final saved = (await again.members()).firstWhere((m) => m.id == tunde.id);
    expect(saved.role, MemberRole.admin);
    expect(saved.status, MemberStatus.suspended);

    final routine = await again.saveRoutine(
      const Routine(
        title: 'Friday wins',
        fields: [RoutineField(label: 'Win')],
      ),
    );
    expect(routine.id, isNotEmpty);
    expect(await again.routines(), hasLength(5));
    await again.deleteRoutine(routine);
    expect(await again.routines(), hasLength(4));
    final org = await again.organogram();
    expect(org.single.name, 'Ibrahim Musa');
    expect(org.single.children.map((n) => n.name), [
      'Chioma Okafor',
      'Ngozi Adeyemi',
    ]);
    // Tunde was deactivated above, so three people report to Chioma.
    expect(org.single.children.first.children, hasLength(3));
    expect(org.single.size, 5);
    final logs = await again.routineLogs((await again.routines()).first);
    expect(logs.dates, hasLength(6));
    expect(logs.rows.first.cells, hasLength(6));
  });

  group('live admin', () {
    late _Transport transport;
    late LiveAdminRepository repository;
    setUp(() {
      transport = _Transport();
      repository = LiveAdminRepository(
        transport,
        workspace: AccountWorkspace.fromJson({
          'id': 'ws',
          'name': 'Acme',
          'kind': 'business',
          'approval_status': 'approved',
        }),
        me: 'u-me',
      );
    });

    test('lists members, then pending invites', () async {
      final members = await repository.members();
      expect(members.map((m) => m.name), [
        'Me Owner',
        'Tunde Bakare',
        'Ada Obi',
      ]);
      expect(members.first.me, isTrue);
      expect(members[1].status, MemberStatus.suspended);
      expect(members.last.invite, isTrue);
    });

    test('member actions use the membership and invite endpoints', () async {
      final members = await repository.members();
      await repository.setRole(members[1], MemberRole.admin);
      await repository.setActive(members[1], true);
      await repository.remove(members.last);
      await repository.invite((
        firstName: 'Bola',
        lastName: '',
        email: 'bola@acme.co',
        jobTitle: '',
        role: MemberRole.admin,
      ));
      expect(
        [for (final w in transport.writes) '${w.$1} ${w.$2}'],
        [
          'PATCH /workspace/update-member-role/ws/m2/',
          'PATCH /workspace/update-member-status/ws/m2/',
          'DELETE /workspace/cancel-invite/ws/i1/',
          'POST /workspace/invite-member/ws/',
        ],
      );
      expect(
        [for (final w in transport.writes) w.$3],
        [
          {'role': 'admin'},
          {'status': 'active'},
          null,
          {'email': 'bola@acme.co', 'role': 'admin', 'first_name': 'Bola'},
        ],
      );
    });

    test('fills team, manager and phone from the people directory', () async {
      final tunde = (await repository.members())[1];
      expect(tunde.jobTitle, 'Backend Engineer');
      expect((tunde.team, tunde.teamId), ('Tech Team', 't1'));
      expect(tunde.phone, '+234 803 555 0142');
      expect(tunde.reportsTo, isEmpty);
    });

    test('saves a profile through update-person', () async {
      final tunde = (await repository.members())[1];
      final saved = await repository.updatePerson(
        tunde,
        validPersonEdit((
          firstName: ' Tunde ',
          lastName: 'Bakare-Ade',
          jobTitle: 'Treasurer',
          phone: '',
          location: 'Lagos',
          teamId: 't2',
          reportsToId: 'u-me',
        )),
      );
      expect(transport.writes.single.$2, '/people/update-person/ws/u-tunde/');
      expect(transport.writes.single.$3, {
        'first_name': 'Tunde',
        'last_name': 'Bakare-Ade',
        'job_title': 'Treasurer',
        'phone': null,
        'location': 'Lagos',
        'team_id': 't2',
        'reports_to_id': 'u-me',
      });
      expect(saved.name, 'Tunde Bakare-Ade');
      expect((saved.team, saved.teamId), ('Finance', 't2'));
      expect((saved.reportsTo, saved.reportsToId), ('Me Owner', 'u-me'));
      expect(saved.location, 'Lagos');
    });

    test('reads the organogram tree', () async {
      final org = await repository.organogram();
      expect(org.single.name, 'Me Owner');
      expect(org.single.children.single.jobTitle, 'Engineer');
    });

    test('saves a report routine with its questions', () async {
      await repository.saveRoutine(
        const Routine(
          title: 'Daily',
          fields: [RoutineField(label: 'Done?', type: RoutineFieldType.short)],
        ),
      );
      final (method, path, body) = transport.writes.single;
      expect((method, path), ('POST', '/routine/create-routine/ws/'));
      body as Map;
      expect(body['review_mode'], 'manager');
      expect(body['assignee_scope'], 'all');
      expect(body['weekday'], isNull);
      expect(body['fields'], [
        {
          'label': 'Done?',
          'field_type': 'short',
          'required': true,
          'options': <String>[],
          'position': 0,
        },
      ]);
    });

    test('saves workspace settings', () async {
      await repository.saveSettings(
        const WorkspaceSettings(
          name: 'Acme',
          days: {'Fri', 'Mon'},
          confidentialByDefault: true,
          board: false,
        ),
      );
      final (method, path, body) = transport.writes.single;
      expect((method, path), ('PUT', '/workspace/update-settings/ws/'));
      body as Map;
      expect(body['working_days'], ['Mon', 'Fri']);
      expect(body['default_task_visibility'], 'confidential');
      expect(body['gamification'], {
        'points': true,
        'badges': true,
        'board': false,
      });
    });
  });
}

Map<String, Object?> _user(String id, String first, String last) => {
  'id': id,
  'email': '$first@acme.co'.toLowerCase(),
  'first_name': first,
  'last_name': last,
  'photo': null,
};

class _Transport implements NetworkCallsRepository {
  final writes = <(String, String, Object?)>[];

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    final Object body = switch (path) {
      '/workspace/list-members/ws/' => {
        'items': [
          {
            'id': 'm1',
            'user': _user('u-me', 'Me', 'Owner'),
            'role': 'owner',
            'status': 'active',
          },
          {
            'id': 'm2',
            'user': _user('u-tunde', 'Tunde', 'Bakare'),
            'role': 'member',
            'status': 'suspended',
            'job_title': 'Engineer',
          },
        ],
      },
      '/workspace/list-invites/ws/' => {
        'items': [
          {
            'id': 'i1',
            'email': 'ada@acme.co',
            'first_name': 'Ada',
            'last_name': 'Obi',
            'role': 'member',
            'status': 'pending',
          },
        ],
      },
      '/people/list-people/ws/' => {
        'items': [
          {
            ..._user('u-tunde', 'Tunde', 'Bakare'),
            'job_title': 'Backend Engineer',
            'phone': '+234 803 555 0142',
            'team': {'id': 't1', 'name': 'Tech Team'},
            'reports_to': null,
          },
        ],
      },
      '/people/get-organogram/ws/' => [
        {
          'person': _user('u-me', 'Me', 'Owner'),
          'children': [
            {
              'person': {
                ..._user('u-tunde', 'Tunde', 'Bakare'),
                'job_title': 'Engineer',
              },
              'children': [],
            },
          ],
        },
      ],
      _ => fail('Unexpected read $path'),
    };
    return ApiResponse<T>.success(body as T);
  }

  Future<ApiResponse<T>> _write<T>(
    String method,
    String path,
    Object? data,
  ) async {
    writes.add((method, path, data));
    final Object body = path.startsWith('/routine/')
        ? {'id': 'r1', 'title': 'Daily', 'kind': 'report'}
        : path.contains('update-person')
        ? {
            ..._user('u-tunde', 'Tunde', 'Bakare-Ade'),
            'job_title': 'Treasurer',
            'location': 'Lagos',
            'reports_to': _user('u-me', 'Me', 'Owner'),
            'teams': [
              {'id': 't0', 'name': 'Old Team'},
              {'id': 't2', 'name': 'Finance'},
            ],
          }
        : path.contains('invite-member')
        ? {'id': 'i2', 'email': 'bola@acme.co', 'role': 'admin'}
        : {'message': 'ok'};
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) => _write('POST', path, data);

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) => _write('PUT', path, data);

  @override
  Future<ApiResponse<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) => _write('PATCH', path, data);

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) => _write('DELETE', path, data);
}
