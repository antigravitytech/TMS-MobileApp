import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/alumni/application/alumni_controller.dart';
import 'package:sabi_pipu_tms/modules/alumni/application/alumni_dues.dart';
import 'package:sabi_pipu_tms/modules/alumni/data/alumni_dues_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/splash_screen.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/shared/kit/kit_visuals.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _alumni = AccountWorkspace.fromJson({
  'id': 'alumni',
  'kind': 'specials',
  'subtype': 'alumni',
  'name': 'Fixture alumni',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'member',
  email: 'alumni@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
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
  late _DuesTransport transport;
  final provider = alumniDuesProvider(_alumni.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  setUp(() {
    transport = _DuesTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_alumni]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
  });

  test(
    'reloads after a lost payment response and rejects stale payment and removal',
    () async {
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      await controller.add('Ada', '100.50');

      final quote = container
          .read(provider)
          .requireValue
          .snapshot
          .workspace
          .items(WorkspaceSection.dues)
          .single;
      transport.losePaymentResponse = true;
      await expectLater(
        controller.pay(quote, 5025),
        throwsA(isA<AccountFailure>()),
      );
      final snapshot = container.read(provider).requireValue.snapshot;
      expect(snapshot.target, 25000);
      expect(snapshot.workspace.items(WorkspaceSection.dues).single.paid, 5025);
      await expectLater(
        controller.pay(quote, 5025),
        throwsA(AlumniDuesInputError.changed),
      );
      await expectLater(
        controller.remove(quote),
        throwsA(AlumniDuesInputError.changed),
      );
      expect(transport.writes.map((request) => request['action']), [
        'add',
        'pay',
      ]);
    },
  );

  test(
    'validates notices and polls, blocks a second poll and changes a vote',
    () async {
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final controller = container.read(provider.notifier);

      await expectLater(
        controller.postNotice('  '),
        throwsA(AlumniDuesInputError.notice),
      );
      await controller.postNotice(' Reunion dues close Friday ');
      expect(transport.writes.last, {
        'module': 'notices',
        'action': 'add',
        'fields': {'title': 'Reunion dues close Friday'},
      });

      for (final options in ['Only one', 'Yes\nyes', 'Lagos, Ikeja\nAbuja']) {
        await expectLater(
          controller.createPoll('Venue?', options),
          throwsA(AlumniDuesInputError.options),
        );
      }
      await expectLater(
        controller.createPoll(' ', 'Yes\nNo'),
        throwsA(AlumniDuesInputError.question),
      );

      transport.pollAppearsBeforeCreate = true;
      await expectLater(
        controller.createPoll('Venue?', 'Lagos\nAbuja'),
        throwsA(AlumniDuesInputError.existingPoll),
      );
      expect(transport.writes.where((w) => w['module'] == 'poll'), isEmpty);
      final poll = container
          .read(provider)
          .requireValue
          .snapshot
          .workspace
          .items(WorkspaceSection.poll)
          .single;
      expect(poll.title, 'Reunion venue?');

      await controller.vote(poll, 1);
      await controller.vote(poll, 1);
      await controller.vote(poll, 0);
      expect(
        transport.writes
            .where((w) => w['module'] == 'poll')
            .map((w) => w['option']),
        [1, 0],
      );
      expect(transport.votes, [3, 1]);
      await expectLater(
        controller.vote(poll, 5),
        throwsA(isA<AccountFailure>()),
      );
    },
  );

  test(
    'keeps cards in their columns and checks committee and directory changes',
    () async {
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      List<dynamic> board() =>
          container.read(provider).requireValue.snapshot.committees;

      final events = board().first;
      expect(board().map((c) => c.name), ['Events', 'Welfare']);
      expect(events.cards.map((c) => c.title), ['Book venue', 'Hire DJ']);
      expect(board().last.cards.map((c) => c.title), ['Visit Bola']);

      // Someone else reorders the column: the stale card is not removed.
      final hire = events.cards.last;
      (transport.columns.first['items'] as List)
        ..clear()
        ..addAll(<String>['Hire DJ', 'Print banners']);
      await expectLater(
        controller.removeCard(events, hire),
        throwsA(AlumniDuesInputError.changed),
      );
      expect(transport.writes, isEmpty);
      final fresh = board().first;
      await controller.removeCard(fresh, fresh.cards.first);
      expect(transport.writes.last, {
        'module': 'committees',
        'action': 'remove_card',
        'column': 'col-events',
        'index': 0,
      });
      expect(board().first.cards.map((c) => c.title), ['Print banners']);

      await controller.setCommitteeMembers(board().last, 'u-tunde', ['u-ada']);
      expect(transport.writes.last, {
        'module': 'committees',
        'action': 'members',
        'column': 'col-welfare',
        'lead': 'u-tunde',
        'user_ids': ['u-tunde', 'u-ada'],
      });
      await expectLater(
        controller.addCommittee('  '),
        throwsA(AlumniDuesInputError.committee),
      );
      await controller.addCommittee('Reunion');
      await controller.removeCommittee(board().last);
      expect(transport.columns.map((c) => c['name']), ['Events', 'Welfare']);

      await controller.addClassmate(' Chidi ');
      WorkspaceRecord chidi() => container
          .read(provider)
          .requireValue
          .snapshot
          .workspace
          .items(WorkspaceSection.directory)
          .single;
      expect(chidi().title, 'Chidi');
      expect(chidi().activity, 0);
      await controller.setActivity(chidi(), AlumniActivity.occasional);
      expect(transport.writes.last['status'], 'maybe');
      expect(chidi().activity, 1);
      await controller.removeClassmate(chidi());
      expect(transport.directory, isEmpty);
    },
  );

  testWidgets(
    'loads the live dues ledger from Home and adds, pays and removes a pledge',
    (tester) async {
      if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
      } else {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: catalog),
        ),
      );
      await tester.pump();
      final splash = find.byType(SplashScreen);
      for (
        var attempt = 0;
        attempt < 20 && splash.evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(splash);
      expect(find.textContaining('Dues of ₦250'), findsOneWidget);
      expect(find.text('Committees · 3 to-dos'), findsOneWidget);
      await tap(find.byTooltip('Quick add'));
      await tap(find.text('Record dues'));
      expect(find.text('Target ₦250'), findsOneWidget);
      await tap(find.text('+ Add pledge'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, ' Ada ');
      await tester.enterText(fields.last, '100.50');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save');
      transport.rejectNext = true;
      await tap(save);
      expect(find.text('100.50'), findsOneWidget);
      expect(
        find.text('Please check your input and try again.'),
        findsOneWidget,
      );
      await tap(save);
      expect(transport.writes.last, {
        'module': 'dues',
        'action': 'add',
        'fields': {'title': 'Ada', 'amount': '100.50'},
      });

      await tap(find.text('Record payment'));
      await tap(find.text('Half ₦50.25'));
      await tap(find.text('Record ₦50.25'));
      expect(transport.writes.last, {
        'module': 'dues',
        'action': 'pay',
        'item': transport.dues.single['id'],
        'amount': '50.25',
      });

      final remove = find.byTooltip('Remove');
      await tap(remove);
      await tap(find.text('Cancel'));
      expect(transport.dues, hasLength(1));
      await tap(remove);
      await tap(find.widgetWithText(FilledButton, 'Remove'));
      expect(transport.writes.last['action'], 'remove');
      expect(transport.dues, isEmpty);

      await tap(find.text('Notices'));
      await tester.enterText(find.byType(TextField).last, 'Dues close Friday');
      await tap(find.text('Post'));
      expect(transport.notices.single['title'], 'Dues close Friday');
      expect(find.text('Dues close Friday'), findsOneWidget);

      await tap(find.text('Poll'));
      await tap(find.byTooltip('Quick add'));
      await tap(find.text('New poll'));
      final pollFields = find.byType(TextField);
      await tester.enterText(pollFields.first, 'Reunion venue?');
      await tester.enterText(pollFields.last, 'Lagos\nAbuja');
      await tap(find.widgetWithText(FilledButton, 'Save'));
      expect(transport.question, 'Reunion venue?');
      await tap(find.text('Abuja'));
      expect(transport.writes.last, {
        'module': 'poll',
        'action': 'vote',
        'option': 1,
      });

      await tap(find.text('Committees'));
      final events = find.ancestor(
        of: find.text('Events'),
        matching: find.byType(KitCard),
      );
      final welfare = find.ancestor(
        of: find.text('Welfare'),
        matching: find.byType(KitCard),
      );
      for (final card in ['Book venue', 'Hire DJ']) {
        expect(
          find.descendant(of: events, matching: find.text(card)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: welfare, matching: find.text('Visit Bola')),
        findsOneWidget,
      );
      expect(find.text('Lead: Ada Okafor · 1 member'), findsOneWidget);

      await tap(find.text('Directory'));
      await tap(find.text('+ Add classmate'));
      expect(
        find.text(
          "This adds them to the class directory only. It doesn't invite "
          'them to the app.',
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).last, 'Chidi');
      await tap(find.widgetWithText(FilledButton, 'Save'));
      expect(transport.directory.single['name'], 'Chidi');
      expect(find.text('Chidi'), findsOneWidget);

      await tap(find.byTooltip('Back'));
      expect(find.textContaining('Dues of ₦250'), findsOneWidget);
      expect(find.textContaining('Abuja leads'), findsOneWidget);
    },
  );
}

class _DuesTransport implements NetworkCallsRepository {
  bool rejectNext = false;
  bool losePaymentResponse = false;
  final writes = <Map<String, dynamic>>[];
  final dues = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];
  final directory = <Map<String, dynamic>>[];
  final columns = <Map<String, dynamic>>[
    {
      'id': 'col-events',
      'name': 'Events',
      'lead': 'u-ada',
      'members': ['u-ada'],
      'items': ['Book venue', 'Hire DJ'],
    },
    {
      'id': 'col-welfare',
      'name': 'Welfare',
      'lead': null,
      'members': [],
      'items': ['Visit Bola'],
    },
  ];

  /// Cards as the module rows carry them; titles repeat across columns on
  /// purpose so grouping must use column_id.
  List<Map<String, dynamic>> get _cards => [
    for (final column in columns)
      for (final title in column['items'] as List)
        {
          'id': '${column['id']}-$title',
          'title': title,
          'column_id': column['id'],
        },
  ];
  String? question;
  List<String> options = [];
  List<int> votes = [];
  int? voted;

  /// Simulates another member starting a poll between load and create.
  bool pollAppearsBeforeCreate = false;

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'dues', 'target': '250.00', 'items': dues},
      {'key': 'notices', 'items': notices},
      {'key': 'committees', 'items': _cards, 'columns': columns},
      {'key': 'directory', 'items': directory},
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
    expectSync(withToken, isTrue);
    if (path == '/home/get-space/alumni/' && pollAppearsBeforeCreate) {
      pollAppearsBeforeCreate = false;
      question = 'Reunion venue?';
      options = ['Lagos', 'Abuja'];
      votes = [2, 1];
    }
    final payload = switch (path) {
      '/home/get-space/alumni/' => _space,
      '/notification/get-unread-count/alumni/' => {'unread': 0},
      '/workspace/list-members/alumni/' => {
        'items': [
          for (final (id, first) in [('u-ada', 'Ada'), ('u-tunde', 'Tunde')])
            {
              'id': 'm-$id',
              'user': {'id': id, 'first_name': first, 'last_name': 'Okafor'},
              'status': 'active',
            },
        ],
        'total_pages': 1,
      },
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
    expectSync(path, '/home/space-action/alumni/');
    expectSync(withToken, isTrue);
    final request = data as Map<String, dynamic>;
    writes.add(request);
    if (rejectNext) {
      rejectNext = false;
      return ApiResponse.error(
        'Fixture validation',
        failureType: NetworkFailureType.validation,
      );
    }
    final module = request['module'];
    if (module == 'notices') {
      notices.add({
        'id': 'notice-${writes.length}',
        ...request['fields'] as Map<String, dynamic>,
        'date': '2026-11-27',
      });
      return ApiResponse.success(_space as T);
    }
    if (module == 'committees') {
      switch (request['action']) {
        case 'add':
          final title = (request['fields'] as Map)['title'];
          columns.add({
            'id': 'col-${writes.length}',
            'name': title,
            'lead': null,
            'members': [],
            'items': [],
          });
        case 'members':
          final column = columns.singleWhere(
            (c) => c['id'] == request['column'],
          );
          column['lead'] = request['lead'];
          column['members'] = request['user_ids'];
        case 'remove_card':
          (columns.singleWhere((c) => c['id'] == request['column'])['items']
                  as List)
              .removeAt(request['index'] as int);
        case 'remove_column':
          columns.removeWhere((c) => c['id'] == request['column']);
      }
      return ApiResponse.success(_space as T);
    }
    if (module == 'directory') {
      switch (request['action']) {
        case 'add':
          directory.add({
            'id': 'person-${writes.length}',
            'name': (request['fields'] as Map)['title'],
            'status': 'invited',
          });
        case 'status':
          directory.singleWhere((p) => p['id'] == request['item'])['status'] =
              request['status'];
        case 'remove':
          directory.removeWhere((p) => p['id'] == request['item']);
      }
      return ApiResponse.success(_space as T);
    }
    if (module == 'poll') {
      if (request['action'] == 'add') {
        final fields = request['fields'] as Map<String, dynamic>;
        question = fields['title'] as String;
        options = (fields['options'] as String).split(', ');
        votes = List.filled(options.length, 0);
      } else {
        final option = request['option'] as int;
        if (voted case final previous?) votes[previous]--;
        votes[option]++;
        voted = option;
      }
      return ApiResponse.success(_space as T);
    }
    switch (request['action']) {
      case 'add':
        dues.add({
          'id': 'due-${writes.length}',
          ...request['fields'] as Map<String, dynamic>,
          'paid': '0.00',
        });
      case 'pay':
        final due = dues.singleWhere((row) => row['id'] == request['item']);
        final total =
            num.parse(due['paid'] as String) +
            num.parse(request['amount'] as String);
        due['paid'] = total.toStringAsFixed(2);
        if (losePaymentResponse) {
          losePaymentResponse = false;
          return ApiResponse.error(
            'Fixture timeout',
            failureType: NetworkFailureType.timeout,
          );
        }
      case 'remove':
        dues.removeWhere((row) => row['id'] == request['item']);
    }
    return ApiResponse.success(_space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
