import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/core/services/shared_pref_service.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/focus_timer.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/application/time_controller.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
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

  Future<TimeSummary> summary() async {
    final space = c.listen(individualSpaceProvider('ws'), (_, _) {});
    addTearDown(space.close);
    final sub = c.listen(timeSummaryProvider('ws'), (_, _) {});
    addTearDown(sub.close);
    await c.read(individualSpaceProvider('ws').future);
    return sub.read()!;
  }

  test('totals this week from the time module and its rate', () async {
    final t = await summary();
    expect(t.entries.map((e) => e.title), ['Logo review', 'Admin work']);
    expect((t.minutes, t.billableMinutes), (150, 90));
    // ₦20,000 an hour for 1.5 billable hours.
    expect((t.rate, t.billableValue), (2000000, 3000000));
    // People statuses and older space statuses use the same stage mapping.
    expect(t.clients, ['Acme', 'Nexora']);
    expect(t.byClient.first, ('Acme', 90));
  });

  test('stopping the timer logs one entry through the space', () async {
    await summary();
    final timer = c.read(focusTimerProvider('ws'));
    timer.choose('Acme');
    timer.start();
    expect(await timer.finish('Focus session', adminClient), isTrue);
    expect(transport.write?.$1, '/home/space-action/ws/');
    final body = transport.write!.$2! as Map;
    expect((body['action'], body['module']), ('add', 'time'));
    final fields = body['fields'] as Map;
    expect(fields['title'], 'Focus session');
    expect(fields['client'], 'Acme');
    expect((fields['hours'], fields['billable']), (.25, true));
  });

  test('a logged entry\'s billing can\'t be changed', () async {
    final t = await summary();
    expect(
      await c.read(timeActionsProvider('ws')).toggleBillable(t.entries.first),
      TimeOutcome.unsupported,
    );
    expect(transport.write, isNull);
  });

  test('time can be logged by hand', () async {
    await summary();
    final actions = c.read(timeActionsProvider('ws'));
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final outcome = await actions.log((
      title: 'Client call',
      client: 'Acme',
      minutes: 90,
      date: yesterday,
      billable: true,
    ));
    expect(outcome, TimeOutcome.saved);
    final fields = (transport.write!.$2! as Map)['fields'] as Map;
    expect(fields['title'], 'Client call');
    expect(fields['client'], 'Acme');
    expect((fields['hours'], fields['billable']), (1.5, true));
    expect(fields['date'], yesterday.toIso8601String().split('T').first);
  });

  test('admin time is never billable; bad entries send nothing', () async {
    await summary();
    final actions = c.read(timeActionsProvider('ws'));
    await actions.log((
      title: 'Bookkeeping',
      client: null,
      minutes: 30,
      date: DateTime.now(),
      billable: true,
    ));
    final fields = (transport.write!.$2! as Map)['fields'] as Map;
    expect((fields['client'], fields['billable']), ('Admin', false));
    transport.write = null;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    for (final draft in [
      (title: ' ', client: null, minutes: 30, date: DateTime.now()),
      (title: 'Late', client: null, minutes: 30, date: tomorrow),
      (title: 'Long', client: null, minutes: 25 * 60, date: DateTime.now()),
    ]) {
      expect(
        await actions.log((
          title: draft.title,
          client: draft.client,
          minutes: draft.minutes,
          date: draft.date,
          billable: false,
        )),
        TimeOutcome.invalid,
      );
    }
    expect(transport.write, isNull);
  });

  test('a logged entry can be deleted', () async {
    final t = await summary();
    final entry = t.entries.first;
    expect(
      await c.read(timeActionsProvider('ws')).remove(entry),
      TimeOutcome.saved,
    );
    final body = transport.write!.$2! as Map;
    expect(
      (body['action'], body['module'], body['item']),
      ('remove', 'time', entry.id),
    );
  });

  test('a running timer carries on after the app closes', () async {
    var now = DateTime(2026, 11, 27, 9);
    final saved = <WorkspaceRecord>[];
    Future<void> save(WorkspaceRecord r) async => saved.add(r);
    final first = FocusTimer('ws', save, clock: () => now)..choose('Acme');
    await first.start();
    expect(first.running, isTrue);
    // The app closes; an hour later a new timer reads the saved start.
    now = now.add(const Duration(hours: 1));
    final resumed = FocusTimer('ws', save, clock: () => now);
    expect(resumed.running, isTrue);
    expect(resumed.client, 'Acme');
    expect(resumed.elapsed, const Duration(hours: 1));
    expect(await resumed.finish('Focus session', adminClient), isTrue);
    expect((saved.single.duration, saved.single.flagged), (60, true));
    // Once logged, nothing is left to resume.
    expect(FocusTimer('ws', save, clock: () => now).running, isFalse);
  });

  test('a failed save keeps the timer running from the same start', () async {
    var now = DateTime(2026, 11, 27, 9);
    final timer = FocusTimer(
      'ws',
      (_) async => throw Exception('offline'),
      clock: () => now,
    );
    await timer.start();
    now = now.add(const Duration(minutes: 40));
    expect(await timer.finish('Focus session', adminClient), isFalse);
    expect(timer.running, isTrue);
    expect(timer.elapsed, const Duration(minutes: 40));
    expect(FocusTimer('ws', (_) async {}, clock: () => now).running, isTrue);
  });
}

String _today() => DateTime.now().toIso8601String().split('T').first;

Map<String, dynamic> _space() => {
  'kind': 'individual',
  'modules': [
    {
      'type': 'time',
      'key': 'time',
      'rate': '20000.00',
      'items': [
        {
          'id': 't1',
          'title': 'Logo review',
          'client': 'Acme',
          'hours': 1.5,
          'billable': true,
          'date': _today(),
        },
        {
          'id': 't2',
          'title': 'Admin work',
          'hours': 1,
          'billable': false,
          'date': _today(),
        },
      ],
    },
    {
      'type': 'people',
      'key': 'clients',
      'items': [
        {'id': 'c1', 'title': 'Acme', 'status': 'yes'},
        {'id': 'c2', 'title': 'Nexora', 'status': 'doing'},
        {'id': 'c3', 'title': 'Old Co', 'status': 'done'},
        {'id': 'c4', 'title': 'New Lead', 'status': 'maybe'},
      ],
    },
  ],
};

class _Transport implements NetworkCallsRepository {
  (String, Object?)? write;

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async => ApiResponse<T>.success(
    (path.startsWith('/home/get-space') ? _space() : {'items': []}) as T,
  );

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
    return ApiResponse<T>.success(_space() as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
