import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_members_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/data/projects_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_members.dart';

void main() {
  test('preview members add and remove, and the plan follows', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('The preview contacted the network'),
        ),
      ],
    );
    final id = (await c.read(projectsRepositoryProvider).list()).first.id;
    final plan = c.listen(projectDetailProvider(id), (_, _) {});
    final sub = c.listen(projectMembersProvider(id), (_, _) {});
    addTearDown(plan.close);
    addTearDown(sub.close);
    await c.read(projectDetailProvider(id).future);
    final team = await c.read(projectMembersProvider(id).future);
    expect(team.members.first.role, ProjectMemberRole.pm);
    final newcomer = team.available.first;
    final members = c.read(projectMembersProvider(id).notifier);
    final added = await members.add(newcomer);
    expect(
      c.read(projectMembersProvider(id)).requireValue.available,
      isNot(contains(newcomer)),
    );
    expect(
      (await c.read(projectDetailProvider(id).future)).people.values,
      contains(newcomer.name),
    );
    await expectLater(members.add(newcomer), throwsA(isA<AccountFailure>()));
    await members.remove(added);
    expect(
      c.read(projectMembersProvider(id)).requireValue.members,
      isNot(contains(added)),
    );
    expect(
      (await c.read(projectDetailProvider(id).future)).people.values,
      isNot(contains(newcomer.name)),
    );
    // The PM can't be removed.
    final pm = c.read(projectMembersProvider(id)).requireValue.members.first;
    await members.remove(pm);
    expect(c.read(projectMembersProvider(id)).requireValue.members.first, pm);
  });

  group('live members', () {
    late _Transport transport;
    late ProviderContainer c;

    setUp(() {
      transport = _Transport();
      c = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          networkCallsRepositoryProvider.overrideWithValue(transport),
          activeLiveWorkspaceProvider.overrideWithValue(
            AccountWorkspace.fromJson({
              'id': 'ws',
              'name': 'Acme',
              'kind': 'business',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
    });

    test('roles, stats and candidates come from the server', () async {
      final sub = c.listen(projectMembersProvider('p1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(projectMembersProvider('p1').future);
      expect(
        transport.reads,
        containsAll([
          '/project/get-project/p1/',
          '/workspace/list-members/ws/',
        ]),
      );
      expect(transport.query, {'status': 'active', 'page_size': 100});
      expect(
        [for (final m in team.members) m.role],
        [
          ProjectMemberRole.pm,
          ProjectMemberRole.alternate,
          ProjectMemberRole.member,
        ],
      );
      final member = team.members.last;
      expect(member.name, 'Tunde Bakare');
      expect((member.assigned, member.completed, member.onTime), (4, 3, 75.0));
      expect(team.available.map((p) => p.name), ['Mia Member']);
    });

    test('adding posts the user and removing deletes the membership', () async {
      final sub = c.listen(projectMembersProvider('p1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(projectMembersProvider('p1').future);
      final members = c.read(projectMembersProvider('p1').notifier);
      await members.add(team.available.single);
      expect(transport.write?.$1, '/project/add-member/p1/');
      expect(transport.write?.$2, {'user_id': 'u-mia'});
      expect(
        c.read(projectMembersProvider('p1')).requireValue.members.last.name,
        'Mia Member',
      );
      await members.remove(team.members.last);
      expect(transport.deleted, '/project/remove-member/p1/m-tunde/');
    });

    test('a refused removal puts the member back', () async {
      final sub = c.listen(projectMembersProvider('p1'), (_, _) {});
      addTearDown(sub.close);
      final team = await c.read(projectMembersProvider('p1').future);
      transport.refuseDelete = true;
      await expectLater(
        c.read(projectMembersProvider('p1').notifier).remove(team.members.last),
        throwsA(
          isA<AccountFailure>().having(
            (e) => e.type,
            'type',
            NetworkFailureType.conflict,
          ),
        ),
      );
      expect(
        c.read(projectMembersProvider('p1')).requireValue.members,
        hasLength(3),
      );
    });
  });
}

Map<String, dynamic> _user(String id, String first, String last) => {
  'id': id,
  'email': '${first.toLowerCase()}@example.test',
  'first_name': first,
  'last_name': last,
  'photo': null,
};

Map<String, dynamic> _membership(
  String id,
  Map<String, dynamic> user, {
  int assigned = 0,
  int completed = 0,
  double onTime = 0,
}) => {
  'id': id,
  'project_id': 'p1',
  'user': user,
  'workspace_role': 'member',
  'assigned_tasks': assigned,
  'completed_tasks': completed,
  'on_time_rate': onTime,
};

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  Map<String, dynamic>? query;
  (String, Object?)? write;
  String? deleted;
  var refuseDelete = false;

  static final _chioma = _user('u-chioma', 'Chioma', 'Okafor');
  static final _ada = _user('u-ada', 'Ada', 'Obi');
  static final _tunde = _user('u-tunde', 'Tunde', 'Bakare');
  static final _mia = _user('u-mia', 'Mia', 'Member');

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
    reads.add(path);
    if (path.startsWith('/workspace/')) {
      query = queryParameters;
      return ApiResponse<T>.success(
        <String, dynamic>{
              'items': [
                for (final u in [_chioma, _ada, _tunde, _mia])
                  {'id': 'w-${u['id']}', 'user': u, 'status': 'active'},
              ],
            }
            as T,
      );
    }
    return ApiResponse<T>.success(
      <String, dynamic>{
            'id': 'p1',
            'owner': _chioma,
            'alternate_owner': _ada,
            'members': [
              _membership(
                'm-tunde',
                _tunde,
                assigned: 4,
                completed: 3,
                onTime: 75,
              ),
              _membership('m-ada', _ada),
              _membership('m-chioma', _chioma),
            ],
          }
          as T,
    );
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
  }) async {
    write = (path, data);
    return ApiResponse<T>.success(_membership('m-mia', _mia) as T);
  }

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async {
    if (refuseDelete) {
      return ApiResponse<T>.error(
        'Fixture conflict',
        failureType: NetworkFailureType.conflict,
      );
    }
    deleted = path;
    return ApiResponse<T>.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
