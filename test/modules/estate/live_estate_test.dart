import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/splash_screen.dart';
import 'package:sabi_pipu_tms/modules/estate/application/estate_space.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _estate = AccountWorkspace.fromJson({
  'id': 'estate',
  'kind': 'specials',
  'subtype': 'estate',
  'name': 'Fixture estate',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'resident',
  email: 'estate@example.test',
  firstName: 'Fixture',
  lastName: 'Resident',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _member;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late ProviderContainer container;
  late _EstateTransport transport;
  final provider = estateSpaceProvider(_estate.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  setUp(() {
    transport = _EstateTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_estate]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
  });

  Future<EstateSpace> ready() async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  List<WorkspaceRecord> rows(WorkspaceSection section) => container
      .read(provider)
      .requireValue
      .snapshot
      .workspace
      .items(section)
      .toList();

  test(
    'records levies and refuses a payment against a changed balance',
    () async {
      final space = await ready();
      await expectLater(
        space.addLevy(' ', '100'),
        throwsA(EstateInputError.house),
      );
      await expectLater(
        space.addLevy('House 5', '0'),
        throwsA(EstateInputError.amount),
      );
      await space.addLevy(' House 5 ', '120.00');
      expect(transport.writes.last, {
        'module': 'levies',
        'action': 'add',
        'fields': {'title': 'House 5', 'amount': '120.00'},
      });
      final quote = rows(WorkspaceSection.levies).single;
      expect(container.read(provider).requireValue.snapshot.target, 60000);

      // Another resident records a payment first.
      transport.levies.single['paid'] = '20.00';
      await expectLater(
        space.payLevy(quote, 5000),
        throwsA(EstateInputError.changed),
      );
      expect(rows(WorkspaceSection.levies).single.paid, 2000);
      final fresh = rows(WorkspaceSection.levies).single;
      await space.payLevy(fresh, 10000);
      expect(transport.writes.last, {
        'module': 'levies',
        'action': 'pay',
        'item': fresh.id,
        'amount': '100.00',
      });
      expect(rows(WorkspaceSection.levies).single.outstanding, 0);
    },
  );

  test(
    'moves facility issues through open, doing and done, and removes one',
    () async {
      final space = await ready();
      await space.addIssue('Water leak by Gate 2');
      final issue = rows(WorkspaceSection.issues).single;
      await space.setIssueStage(issue, 1);
      expect(transport.writes.last['status'], 'doing');
      await space.setIssueStage(rows(WorkspaceSection.issues).single, 2);
      expect(transport.writes.last['status'], 'done');
      expect(rows(WorkspaceSection.issues).single.status, WorkspaceStatus.done);
      await space.setIssueStage(rows(WorkspaceSection.issues).single, 0);
      expect(transport.writes.last['status'], 'open');
      transport.issues.single['title'] = 'Water leak fixed by plumber';
      await expectLater(
        space.removeIssue(issue),
        throwsA(EstateInputError.changed),
      );
      await space.removeIssue(rows(WorkspaceSection.issues).single);
      expect(transport.issues, isEmpty);
    },
  );

  test('posts notices, blocks a second poll and changes a vote', () async {
    final space = await ready();
    await space.postNotice(' Water off on Thursday ');
    expect(transport.notices.single['title'], 'Water off on Thursday');
    await expectLater(
      space.createPoll('Gate?', 'Yes\nyes'),
      throwsA(EstateInputError.options),
    );
    await space.createPoll('Upgrade the gate?', 'Yes\nNo\nNot now');
    expect(transport.writes.last['fields'], {
      'title': 'Upgrade the gate?',
      'options': 'Yes, No, Not now',
    });
    await expectLater(
      space.createPoll('Another?', 'Yes\nNo'),
      throwsA(EstateInputError.existingPoll),
    );
    final poll = rows(WorkspaceSection.poll).single;
    await space.vote(poll, 2);
    await space.vote(poll, 2);
    await space.vote(poll, 0);
    expect(
      transport.writes
          .where((w) => w['action'] == 'vote')
          .map((w) => w['option']),
      [2, 0],
    );
    expect(transport.votes, [1, 0, 0]);
  });

  testWidgets('opens live Estate from Home and reports an issue', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    transport.levies.add({
      'id': 'levy-1',
      'title': 'House 1',
      'amount': '100.00',
      'paid': '40.00',
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final splash = find.byType(SplashScreen);
    for (var i = 0; i < 20 && splash.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(splash);
    expect(find.text('Levies of ₦600 · 1 owing'), findsOneWidget);
    expect(find.text('Gate passes today and soon'), findsNothing);
    await tap(find.byTooltip('Quick add'));
    expect(find.text('New gate pass'), findsOneWidget);
    await tap(find.text('Report an issue'));
    await tester.enterText(find.byType(TextField).first, 'Broken streetlight');
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(transport.issues.single['title'], 'Broken streetlight');
    await tap(find.text('Facility issues'));
    expect(find.text('Broken streetlight'), findsOneWidget);
    await tap(find.text('Levies'));
    expect(find.text('House 1'), findsOneWidget);
  });
}

class _EstateTransport implements NetworkCallsRepository {
  final writes = <Map<String, dynamic>>[];
  final levies = <Map<String, dynamic>>[];
  final issues = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];
  String? question;
  List<String> options = [];
  List<int> votes = [];
  int? voted;

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'levies', 'target': '600.00', 'items': levies},
      {'key': 'issues', 'items': issues},
      {'key': 'notices', 'items': notices},
      {
        'key': 'poll',
        'items': const [],
        'question': question,
        'options': [
          for (final (i, label) in options.indexed)
            {'label': label, 'votes': votes[i]},
        ],
        'voted': voted,
      },
    ],
  };

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onReceiveProgress,
  }) async {
    final payload = switch (path) {
      '/home/get-space/estate/' => _space,
      '/notification/get-unread-count/estate/' => {'unread': 0},
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(payload as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    expectSync(path, '/home/space-action/estate/');
    final request = data as Map<String, dynamic>;
    writes.add(request);
    final fields = request['fields'] as Map<String, dynamic>?;
    final list = switch (request['module']) {
      'levies' => levies,
      'issues' => issues,
      'notices' => notices,
      _ => null,
    };
    switch ((request['module'], request['action'])) {
      case ('poll', 'add'):
        question = fields!['title'] as String;
        options = (fields['options'] as String).split(', ');
        votes = List.filled(options.length, 0);
      case ('poll', 'vote'):
        final option = request['option'] as int;
        if (voted case final previous?) votes[previous]--;
        votes[option]++;
        voted = option;
      case (_, 'add'):
        list!.add({
          'id': '${request['module']}-${writes.length}',
          ...fields!,
          if (request['module'] == 'levies') 'paid': '0.00',
          if (request['module'] == 'issues') 'status': 'open',
        });
      case (_, 'pay'):
        final row = list!.singleWhere((r) => r['id'] == request['item']);
        row['paid'] =
            (num.parse(row['paid'] as String) +
                    num.parse(request['amount'] as String))
                .toStringAsFixed(2);
      case (_, 'status'):
        list!.singleWhere((r) => r['id'] == request['item'])['status'] =
            request['status'];
      case (_, 'remove'):
        list!.removeWhere((r) => r['id'] == request['item']);
    }
    return ApiResponse.success(_space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
