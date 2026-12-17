import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';

/// Plans in the API's shape, so tests read what the server sends.
Json taskJson(String id, [Json more = const {}]) => {
  'id': id,
  'title': id,
  'deliverable': 'd',
  'owner': 'me',
  'duration': 1,
  'effort': null,
  'start': '2026-11-16',
  'state': 'todo',
  'deps': <Object>[],
  'checklist': <Object>[],
  'comments': <Object>[],
  'history': <Object>[],
  ...more,
};

Json deliverableJson(String id, [Json more = const {}]) => {
  'id': id,
  'name': id,
  'owner': 'me',
  'reviewer': 'me',
  'weight': 1,
  'required': true,
  'state': 'not_started',
  'version': 1,
  'evidence': <Object>[],
  'history': <Object>[],
  ...more,
};

Json after(String id, {int lag = 0}) => {'id': id, 'type': 'FS', 'lag': lag};

Json planJson([Json more = const {}]) => {
  'project_id': 'p1',
  'version': 3,
  'mode': 'Simple',
  'outcome': 'Launch',
  'accept_owner': 'me',
  'start': '2026-11-16',
  'deliverables': <Object>[],
  'tasks': <Object>[],
  'milestones': <Object>[],
  // Edited just now, so its health can be judged.
  'activity': [
    {
      'at': DateTime.now().toUtc().toIso8601String(),
      'who': 'me',
      'text': 'Started',
    },
  ],
  ...more,
};

ProjectPlan plan([Json more = const {}]) =>
    ProjectPlan.fromJson(planJson(more));

Json person(String id, String first, [String last = 'Obi']) => {
  'id': id,
  'first_name': first,
  'last_name': last,
  'email': '$id@example.test',
};

const everything = {
  'can_manage': true,
  'can_invite': true,
  'can_lead': true,
  'can_decide': true,
  'can_see_money': true,
  'can_edit_money': true,
};

Json memberJson(String id, String first, String role) => {
  'id': 'member-$id',
  'user': person(id, first),
  'role': role,
  'title': null,
};

Json projectJson([Json more = const {}]) => {
  'id': 'p1',
  'name': 'Portal',
  'description': 'Launch',
  'health': 'on_track',
  'visibility': 'public',
  'color': '#6658c0',
  'start_date': '2026-11-16',
  'target_date': '2026-12-18',
  'owner': person('me', 'Ari'),
  'alternate_owner': null,
  'members': [
    memberJson('me', 'Ari', 'project_manager'),
    memberJson('ada', 'Ada', 'member'),
    memberJson('ben', 'Ben', 'member'),
  ],
  'invites': <Object>[],
  'my_role': 'project_manager',
  'permissions': everything,
  ...more,
};

typedef Sent = ({String method, String path, Object? data, Json? query});

/// Stands in for the network: answers each `METHOD path` from [answers] and
/// keeps what was sent. An unexpected call fails the test.
class FakeNetwork implements NetworkCallsRepository {
  FakeNetwork([Map<String, Object? Function(Sent sent)>? answers])
    : answers = {...?answers};

  final Map<String, Object? Function(Sent sent)> answers;
  final sent = <Sent>[];
  final unexpected = <String>[];

  List<Json> bodies(String call) => [
    for (final s in sent)
      if ('${s.method} ${s.path}' == call) s.data! as Json,
  ];
  int count(String call) =>
      sent.where((s) => '${s.method} ${s.path}' == call).length;

  Future<ApiResponse<T>> _send<T>(
    String method,
    String path, [
    Object? data,
    Json? query,
  ]) async {
    final answer = answers['$method $path'];
    if (answer == null) {
      unexpected.add('$method $path');
      fail('Unexpected $method $path');
    }
    final call = (method: method, path: path, data: data, query: query);
    sent.add(call);
    final body = answer(call);
    if (body is Refused) {
      return ApiResponse<T>.error(
        'Refused',
        statusCode: body.status,
        failureType: body.type,
      );
    }
    return ApiResponse<T>.success((body ?? const <String, dynamic>{}) as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final method = RegExp(
      r'"(\w+)"',
    ).firstMatch('${invocation.memberName}')![1]!.toUpperCase();
    return _send<Object>(
      method,
      invocation.positionalArguments.first as String,
      invocation.namedArguments[#data],
      invocation.namedArguments[#queryParameters] as Json?,
    );
  }
}

/// An answer the server refuses with.
class Refused {
  const Refused(this.status, this.type);
  static const stale = Refused(409, NetworkFailureType.conflict);
  final int status;
  final NetworkFailureType type;
}

Matcher failsWith(NetworkFailureType type) =>
    throwsA(isA<AccountFailure>().having((f) => f.type, 'type', type));

const me = Account(
  id: 'me',
  email: 'me@example.test',
  firstName: 'Ari',
  lastName: 'Obi',
  verified: true,
);

/// The app signed in as [me] over [network], which belongs to [spaces].
/// Null [spaces] can't be read.
ProviderContainer liveContainer(
  FakeNetwork network, {
  List<AccountWorkspace>? spaces = const [],
}) {
  final c = ProviderContainer.test(
    overrides: [
      environmentProvider.overrideWithValue(
        const AppEnvironment(source: DataSource.live),
      ),
      networkCallsRepositoryProvider.overrideWithValue(network),
      accountWorkspacesProvider.overrideWith(
        (_) async =>
            spaces ??
            (throw const AccountFailure(NetworkFailureType.connection)),
      ),
      activeLiveWorkspaceProvider.overrideWithValue(
        AccountWorkspace.fromJson(const {
          'id': 'ws',
          'name': 'Fixture',
          'kind': 'business',
          'approval_status': 'approved',
        }),
      ),
    ],
  );
  c.read(accountSessionProvider.notifier).update(me);
  return c;
}

/// A network holding one project whose plan changes as it is saved.
FakeNetwork projectNetwork({Json? project, Json? plan}) {
  final network = FakeNetwork();
  var now = plan ?? planJson();
  Object save(Json next) =>
      now = {...next, 'version': (now['version'] as int) + 1};
  bool stale(Sent s) => (s.data! as Json)['base_version'] != now['version'];
  network.answers.addAll({
    'GET /project/get-project/p1/': (_) => project ?? projectJson(),
    'GET /project/get-plan/p1/': (_) => now,
    'PUT /project/update-plan/p1/': (s) =>
        stale(s) ? Refused.stale : save((s.data! as Json)['plan'] as Json),
    for (final t in now['tasks'] as List)
      'PUT /project/update-plan-task/p1/${(t as Json)['id']}/': (s) => stale(s)
          ? Refused.stale
          : save({
              ...now,
              'tasks': [
                for (final row in now['tasks'] as List)
                  (row as Json)['id'] == t['id']
                      ? {...row, ...(s.data! as Json)['task'] as Json}
                      : row,
              ],
            }),
  });
  return network;
}
