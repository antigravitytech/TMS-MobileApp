import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/reports/data/reports_repository.dart';
import 'package:sabi_pipu_tms/modules/reports/presentation/reports_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late _TeamTransport transport;
  late LiveReportsRepository repo;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  setUp(() {
    transport = _TeamTransport();
    repo = LiveReportsRepository(
      transport,
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Fixture',
        'kind': 'business',
        'approval_status': 'approved',
      }),
    );
  });

  test('skips an empty routine and keeps members from later rosters', () async {
    transport.status = [
      {
        'routine': {'title': 'Empty routine'},
        'members': [],
      },
      {
        'routine': {'title': 'Engineering report'},
        'members': [
          {'user': _user('ari', 'Ari'), 'logged': true},
          {'user': _user('lee', 'Lee'), 'logged': false},
        ],
      },
    ];
    transport.summaries = [_summary('ari', _date(0), 'Finished the rollout')];
    final team = (await repo.team())!;
    expect(team.title, 'Engineering report');
    expect(team.hasCompleteRoster, isTrue);
    expect(team.people.map((p) => (p.name, p.sent, p.done)), [
      ('Ari', true, 'Finished the rollout'),
      ('Lee', false, ''),
    ]);
    expect(transport.directoryPages, isEmpty);
  });

  testWidgets('shows dated summaries when there is no roster today', (
    tester,
  ) async {
    transport.summaries = {
      'items': [
        _summary('ari', _date(3), 'Older work'),
        _summary('ari', _date(1), 'Tested the release'),
        _summary('lee', _date(1), 'Reviewed the changes'),
      ],
    };
    final container = ProviderContainer.test(
      overrides: [reportsRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          assetLoader: catalog,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              home: const ReportsScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Team summaries'));
    await tester.pumpAndSettle();

    final day = DateFormat.yMMMd('en').format(DateTime.parse(_date(1)));
    expect(find.text('$day · Team summaries'), findsOneWidget);
    expect(find.text('2 reports submitted'), findsOneWidget);
    expect(find.text('Ari'), findsOneWidget);
    expect(find.text('Lee'), findsOneWidget);
    expect(find.textContaining('Tested the release'), findsOneWidget);
    expect(find.textContaining('Older work'), findsNothing);
    expect(transport.days, 7);
    expect(transport.directoryPages, [1, 2]);
  });

  test('includes submitted summaries from outside today’s roster', () async {
    transport.status = [
      {
        'routine': {'title': 'Engineering report'},
        'members': [
          {'user': _user('ari', 'Ari'), 'logged': false},
        ],
      },
    ];
    transport.summaries = [_summary('lee', _date(0), 'Fixed a bug')];
    final team = (await repo.team())!;
    expect(team.hasCompleteRoster, isFalse);
    expect(team.people.map((p) => (p.name, p.sent)), [
      ('Ari', false),
      ('Lee', true),
    ]);
  });

  test(
    'shows visible summaries when manager roster access is forbidden',
    () async {
      transport.statusCode = 403;
      transport.summaries = [_summary('lee', _date(0), 'Fixed a bug')];
      final team = (await repo.team())!;
      expect(team.hasCompleteRoster, isFalse);
      expect(team.people.single.name, 'Lee');
      expect(team.people.single.done, 'Fixed a bug');
    },
  );

  test('keeps an expired session visible instead of falling back', () async {
    transport.statusCode = 401;
    transport.summaries = [_summary('lee', _date(0), 'Fixed a bug')];
    await expectLater(
      repo.team(),
      throwsA(
        isA<AccountFailure>().having(
          (error) => error.type,
          'type',
          NetworkFailureType.unauthorized,
        ),
      ),
    );
  });

  test('returns an empty state only when both sources have no rows', () async {
    expect(await repo.team(), isNull);
  });
}

String _date(int daysAgo) {
  final now = DateTime.now();
  return DateFormat(
    'yyyy-MM-dd',
  ).format(DateTime(now.year, now.month, now.day - daysAgo));
}

Map<String, Object> _user(String id, String name) => {
  'id': id,
  'first_name': name,
};
Map<String, Object> _summary(String id, String date, String done) => {
  'user_id': id,
  'date': date,
  'submitted': true,
  'done': done,
};

class _TeamTransport implements NetworkCallsRepository {
  Object status = const [];
  Object summaries = const [];
  int? statusCode, days;
  final directoryPages = <int>[];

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
    if (path == '/routine/team-status/ws/' && statusCode != null) {
      return ApiResponse<T>.error('Fixture restricted', statusCode: statusCode);
    }
    if (path == '/routine/list-summaries/ws/') {
      days = queryParameters!['days'] as int;
    }
    if (path == '/people/list-people/ws/') {
      directoryPages.add(queryParameters!['page'] as int);
    }
    final Object body = switch (path) {
      '/routine/team-status/ws/' => status,
      '/routine/list-summaries/ws/' => summaries,
      '/routine/list-my-routines/ws/' => const [],
      '/people/list-people/ws/' => <String, dynamic>{
        'items': [
          if (directoryPages.last == 1)
            _user('ari', 'Ari')
          else
            _user('lee', 'Lee'),
        ],
        'total_pages': 2,
      },
      _ => fail('Unexpected read $path'),
    };
    return ApiResponse<T>.success(body as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
