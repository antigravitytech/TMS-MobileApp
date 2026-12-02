import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/gigs_controller.dart';

const _draft = (
  name: 'Logo design',
  description: 'A new mark',
  milestones: ['Brief', 'Concepts', 'Final files'],
  client: 'New client',
);

void main() {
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
            'name': 'Studio',
            'kind': 'individual',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
  });

  Future<GigsController> load() async {
    final sub = c.listen(gigsProvider('ws'), (_, _) {});
    addTearDown(sub.close);
    await c.read(gigsProvider('ws').future);
    return c.read(gigsProvider('ws').notifier);
  }

  List<String> paths() => [for (final w in transport.writes) w.$1];

  test('a start that loses a milestone keeps the rest to retry', () async {
    final gigs = await load();
    transport.failing = {'Concepts'};
    expect(await gigs.start(_draft), GigOutcome.partial);
    // Concepts failed (not recorded), so Final files isn't attempted.
    expect(paths(), [
      '/project/create-project/ws/',
      '/project/create-milestone/new/',
    ]);
    final gig = c.read(gigsProvider('ws')).requireValue.first;
    expect(gig.milestones, ['Brief']);
    expect(missingMilestones(gig).map((m) => m.name), [
      'Concepts',
      'Final files',
    ]);

    transport
      ..failing = {}
      ..writes.clear()
      ..project = {
        'id': 'new',
        'name': 'Logo design',
        'milestones': [
          {'id': 'm1', 'name': 'Brief', 'position': 0},
          {'id': 'm2', 'name': 'Concepts', 'position': 1},
          {'id': 'm3', 'name': 'Final files', 'position': 2},
        ],
      };
    expect(await gigs.recover(gig), GigOutcome.saved);
    expect(paths(), [
      '/project/create-milestone/new/',
      '/project/create-milestone/new/',
    ]);
    final positions = [
      for (final w in transport.writes) (w.$2! as Map)['position'],
    ];
    expect(positions, [1, 2]);
    final recovered = c.read(gigsProvider('ws')).requireValue.first;
    expect(recovered.milestones, ['Brief', 'Concepts', 'Final files']);
    expect(missingMilestones(recovered), isEmpty);
  });

  test('editing sends only what changed, then reads the gig once', () async {
    final gigs = await load();
    final gig = c.read(gigsProvider('ws')).requireValue.single;
    expect(gigMilestones(gig).map((m) => m.id), ['m1', 'm2']);
    final outcome = await gigs.save(gig, (
      name: 'Rebrand v2',
      description: gig.notes,
      atRisk: true,
      milestones: [
        (id: 'm1', name: 'Brief', due: DateTime(2026, 12, 2)),
        (id: null, name: 'Launch', due: null),
      ],
    ));
    expect(outcome, GigOutcome.saved);
    expect(paths(), [
      '/project/update-project/p1/',
      '/project/delete-milestone/p1/m2/',
      '/project/update-milestone/p1/m1/',
      '/project/create-milestone/p1/',
    ]);
    final details = transport.writes
        .firstWhere((w) => w.$1.contains('update-project'))
        .$2;
    expect(details, {'name': 'Rebrand v2', 'health': 'at_risk'});
    final moved = transport.writes
        .firstWhere((w) => w.$1.contains('update-milestone'))
        .$2;
    expect(moved, {'name': 'Brief', 'due_date': '2026-12-02', 'position': 0});
    expect(transport.reads.where((r) => r.contains('get-project')), [
      '/project/get-project/p1/',
    ]);
  });

  test('an unchanged gig sends nothing but the read', () async {
    final gigs = await load();
    final gig = c.read(gigsProvider('ws')).requireValue.single;
    await gigs.save(gig, (
      name: gig.title,
      description: gig.notes,
      atRisk: gig.atRisk,
      milestones: gigMilestones(gig),
    ));
    expect(transport.writes, isEmpty);
  });

  test('a failed milestone is kept to retry; others still save', () async {
    final gigs = await load();
    final gig = c.read(gigsProvider('ws')).requireValue.single;
    transport.failing = {'Launch'};
    final outcome = await gigs.save(gig, (
      name: 'Rebrand v2',
      description: gig.notes,
      atRisk: false,
      milestones: [
        ...gigMilestones(gig),
        (id: null, name: 'Launch', due: null),
      ],
    ));
    expect(outcome, GigOutcome.partial);
    expect(paths(), contains('/project/update-project/p1/'));
    final saved = c.read(gigsProvider('ws')).requireValue.single;
    expect(missingMilestones(saved).single.name, 'Launch');
  });

  test('a gig needs a name and distinct milestone names', () async {
    final gigs = await load();
    final gig = c.read(gigsProvider('ws')).requireValue.single;
    for (final edit in <GigEdit>[
      (name: ' ', description: '', atRisk: false, milestones: const []),
      (
        name: 'Ok',
        description: '',
        atRisk: false,
        milestones: const [(id: null, name: ' ', due: null)],
      ),
      (
        name: 'Ok',
        description: '',
        atRisk: false,
        milestones: const [
          (id: null, name: 'Brief', due: null),
          (id: null, name: 'Brief', due: null),
        ],
      ),
    ]) {
      expect(await gigs.save(gig, edit), GigOutcome.invalid);
    }
    expect(transport.writes, isEmpty);
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final writes = <(String, Object?)>[];
  Set<String> failing = {};
  Map<String, dynamic> project = {
    'id': 'p1',
    'name': 'Rebrand v2',
    'health': 'at_risk',
    'milestones': [
      {'id': 'm1', 'name': 'Brief', 'position': 0},
    ],
  };

  ApiResponse<T> _fail<T>() =>
      ApiResponse<T>.error('boom', failureType: NetworkFailureType.server);

  ApiResponse<T> _write<T>(String path, Object? data) {
    if (data is Map && failing.contains(data['name'])) return _fail<T>();
    writes.add((path, data));
    final fields = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final Object body = path.contains('create-project')
        ? {'id': 'new', 'name': fields['name'], 'health': 'on_track'}
        : {'id': 'x', ...fields};
    return ApiResponse<T>.success(body as T);
  }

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
    final Object body = switch (path) {
      _ when path.contains('list-projects') => {
        'items': [
          {
            'id': 'p1',
            'name': 'Rebrand',
            'description': 'New look',
            'health': 'on_track',
          },
        ],
      },
      _ when path.contains('list-milestones') => {
        'items': [
          {'id': 'm1', 'name': 'Brief', 'position': 0},
          {'id': 'm2', 'name': 'Concepts', 'position': 1},
        ],
      },
      _ => project,
    };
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
  }) async => _write<T>(path, data);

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
  }) async => _write<T>(path, data);

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async => _write<T>(path, data);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
