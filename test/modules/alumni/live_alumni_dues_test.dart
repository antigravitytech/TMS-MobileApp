import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/alumni/application/alumni_controller.dart';
import 'package:sabi_pipu_tms/modules/alumni/application/alumni_dues.dart';
import 'package:sabi_pipu_tms/modules/alumni/data/alumni_dues_repository.dart';
import 'package:sabi_pipu_tms/modules/alumni/domain/alumni_board.dart';
import 'package:sabi_pipu_tms/modules/polls/application/polls_controller.dart';
import 'package:sabi_pipu_tms/modules/polls/domain/poll.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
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

  const ada = (id: 'u-ada', name: 'Ada Okafor', detail: '', photo: null);
  const tunde = (id: 'u-tunde', name: 'Tunde Okafor', detail: '', photo: null);

  Future<AlumniDuesController> ready() async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  test('a pledge sends every web field, one row per member', () async {
    final controller = await ready();
    expect(
      () => parseAlumniPledge(amount: '0', paid: ''),
      throwsA(AlumniDuesInputError.amount),
    );
    expect(
      () => parseAlumniPledge(amount: '100', paid: '150'),
      throwsA(AlumniDuesInputError.paid),
    );
    final pledge = parseAlumniPledge(
      amount: '100.50',
      paid: '20',
      due: DateTime(2027, 1, 2),
      note: ' Before the reunion ',
    );
    await expectLater(
      controller.add(const [], pledge),
      throwsA(AlumniDuesInputError.members),
    );
    await controller.add(const [ada, tunde, ada], pledge);
    expect(transport.writes, [
      for (final member in [ada, tunde])
        {
          'module': 'dues',
          'action': 'add',
          'fields': {
            'title': member.name,
            'member': member.id,
            'amount': '100.50',
            'paid': '20.00',
            'due': '2027-01-02',
            'note': 'Before the reunion',
          },
        },
    ]);
    final rows = container
        .read(provider)
        .requireValue
        .snapshot
        .workspace
        .items(WorkspaceSection.dues);
    expect(rows.map((r) => r.title), ['Ada Okafor', 'Tunde Okafor']);
    expect(rows.first.paid, 2000);
    expect(rows.first.notes, 'Before the reunion');
    expect(rows.first.date, DateTime(2027, 1, 2));
  });

  test(
    'reloads after a lost payment response and rejects stale payment and removal',
    () async {
      final controller = await ready();
      await controller.add(const [
        ada,
      ], parseAlumniPledge(amount: '100.50', paid: ''));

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

  test('posts and removes notices', () async {
    final controller = await ready();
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
    final notice = container
        .read(provider)
        .requireValue
        .snapshot
        .workspace
        .items(WorkspaceSection.notices)
        .single;
    await controller.removeNotice(notice);
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'remove',
      'item': notice.id,
    });
    expect(transport.notices, isEmpty);
  });

  test('polls use the /poll/ API with every web field', () async {
    container.listen(pollsProvider(_alumni.id), (_, _) {});
    await container.read(pollsProvider(_alumni.id).future);
    final polls = container.read(pollsProvider(_alumni.id).notifier);
    PollDraft draft(String question, List<String> options) => (
      question: question,
      options: options,
      multiple: true,
      conversationId: 'chat-class',
      closesOn: DateTime(2027, 1, 1),
    );
    await expectLater(
      polls.create(draft('Hi', ['A', 'B'])),
      throwsA(PollInputError.question),
    );
    for (final options in [
      ['Only one', ' '],
      ['Yes', 'yes'],
      [for (var i = 0; i < 11; i++) 'Option $i'],
    ]) {
      await expectLater(
        polls.create(draft('Venue?', options)),
        throwsA(PollInputError.options),
      );
    }
    await polls.create(draft(' Reunion venue? ', ['Lagos', ' ', 'Abuja']));
    expect(_write(transport.pollWrites.single), [
      '/poll/create-poll/alumni/',
      {
        'question': 'Reunion venue?',
        'options': ['Lagos', 'Abuja'],
        'multiple': true,
        'conversation_id': 'chat-class',
        'closes_on': '2027-01-01',
      },
    ]);
    var poll = container.read(pollsProvider(_alumni.id)).requireValue.single;
    expect(poll.question, 'Reunion venue?');
    expect(poll.owner, isTrue);

    await polls.vote(poll, {poll.options.last.id});
    expect(_write(transport.pollWrites.last), [
      '/poll/vote-poll/poll-1/',
      {
        'option_ids': ['poll-1-1'],
      },
    ]);
    poll = container.read(pollsProvider(_alumni.id)).requireValue.single;
    expect(poll.myVotes, {'poll-1-1'});
    expect(poll.options.last.votes, 1);

    await polls.close(poll);
    expect(
      container.read(pollsProvider(_alumni.id)).requireValue.single.closed,
      isTrue,
    );
    await polls.delete(poll);
    expect(transport.pollWrites.last.$1, '/poll/delete-poll/poll-1/');
    expect(container.read(pollsProvider(_alumni.id)).requireValue, isEmpty);
  });

  test(
    'committees take a lead, members and to-dos; directory takes details',
    () async {
      final controller = await ready();
      List<AlumniCommittee> board() =>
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

      await expectLater(
        controller.addTodo(board().first, ' '),
        throwsA(AlumniDuesInputError.todo),
      );
      await controller.addTodo(board().first, ' Book caterer ');
      expect(transport.writes.last, {
        'module': 'committees',
        'action': 'add',
        'fields': {'title': 'Book caterer', 'column': 'Events'},
      });
      expect(board().first.cards.map((c) => c.title), [
        'Print banners',
        'Book caterer',
      ]);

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
      // The fixture keeps only the name, so the lead and members follow.
      await controller.addCommittee(
        'Reunion',
        lead: 'u-ada',
        members: ['u-tunde'],
      );
      final writes = transport.writes.reversed.take(2).toList().reversed;
      expect(writes, [
        {
          'module': 'committees',
          'action': 'add',
          'fields': {
            'title': 'Reunion',
            'lead': 'u-ada',
            'members': 'u-ada,u-tunde',
          },
        },
        {
          'module': 'committees',
          'action': 'members',
          'column': board().last.id,
          'lead': 'u-ada',
          'user_ids': ['u-ada', 'u-tunde'],
        },
      ]);
      expect(board().last.lead, 'u-ada');
      await controller.removeCommittee(board().last);
      expect(transport.columns.map((c) => c['name']), ['Events', 'Welfare']);

      // Classmates join through the workspace invite; the directory keeps
      // their activity.
      transport.directory.add({
        'id': 'person-chidi',
        'name': 'Chidi',
        'role': 'Banker · Lagos',
        'group': 'Exco',
        'status': 'invited',
      });
      await container.refresh(provider.future);
      WorkspaceRecord chidi() => container
          .read(provider)
          .requireValue
          .snapshot
          .workspace
          .items(WorkspaceSection.directory)
          .single;
      expect(chidi().title, 'Chidi');
      expect(chidi().notes, 'Banker · Lagos');
      expect(chidi().group, 'Exco');
      expect(chidi().activity, 3);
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

      // Home, and every alumni tab after it, keeps Family's header (bell,
      // search, the name opening the profile) and the alumni tab bar.
      void expectAlumniChrome() {
        for (final label in ['My tasks', 'Chat', 'Review', 'More']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.byTooltip('Search'), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Back'), findsNothing);
      }

      await tap(splash);
      expect(find.textContaining('Dues of ₦250'), findsOneWidget);
      expectAlumniChrome();
      expect(find.text('Committees · 3 to-dos'), findsOneWidget);
      expect(find.text('2 of 5 sent today’s summary'), findsOneWidget);
      await tap(find.byTooltip('Quick add'));
      await tap(find.text('Record dues'));
      expect(find.text('Target ₦250'), findsOneWidget);
      expectAlumniChrome();
      await tap(find.text('+ Add pledge'));
      expect(find.text('Already paid (₦)'), findsOneWidget);
      expect(find.text('No due date'), findsOneWidget);
      final save = find.widgetWithText(TmsButton, 'Save');
      await tap(save);
      expect(find.text('Pick at least one member.'), findsOneWidget);
      expect(transport.writes, isEmpty);
      // Members are picked from a searchable sheet, not chips.
      await tap(find.text('Pick members'));
      expect(find.text('Treasurer'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'tun');
      await tester.pumpAndSettle();
      expect(find.text('Ada Okafor'), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'treas');
      await tester.pumpAndSettle();
      await tap(find.text('Ada Okafor'));
      expect(find.text('1 selected'), findsOneWidget);
      await tap(find.text('Done'));
      expect(find.text('Ada'), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '100.50');
      await tester.enterText(fields.at(1), '');
      await tester.enterText(fields.at(2), 'Promised at the meeting');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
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
        'fields': {
          'title': 'Ada Okafor',
          'member': 'u-ada',
          'amount': '100.50',
          'paid': '0.00',
          'note': 'Promised at the meeting',
        },
      });
      expect(find.text('Promised at the meeting'), findsOneWidget);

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
      await tap(find.text('Remove').last);
      expect(transport.writes.last['action'], 'remove');
      expect(transport.dues, isEmpty);

      await tap(find.text('Notices'));
      await tester.enterText(find.byType(TextField).last, 'Dues close Friday');
      await tap(find.text('Post'));
      expect(transport.notices.single['title'], 'Dues close Friday');
      expect(find.text('Dues close Friday'), findsOneWidget);

      final notice = find.byTooltip('Remove');
      await tap(notice);
      await tap(find.text('Remove').last);
      expect(transport.notices, isEmpty);

      await tap(find.text('Poll'));
      expect(find.text('No polls yet'), findsOneWidget);
      await tap(find.byTooltip('Quick add'));
      for (final action in [
        'Record dues',
        'New poll',
        'Post notice',
        'Committees',
        'Add classmate',
        'New task',
      ]) {
        expect(find.text(action), findsWidgets);
      }
      await tap(find.text('New poll').last);
      // The chat field always shows, defaulting to not posting anywhere.
      expect(find.text('Post it in a chat'), findsOneWidget);
      expect(find.text('Don’t post in a chat'), findsOneWidget);
      final pollFields = find.byType(TextField);
      await tester.enterText(pollFields.at(0), 'Reunion venue?');
      await tester.enterText(pollFields.at(1), 'Lagos');
      await tester.enterText(pollFields.at(2), 'Abuja');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.text('Create poll'));
      expect(transport.pollWrites.single.$2, {
        'question': 'Reunion venue?',
        'options': ['Lagos', 'Abuja'],
        'multiple': false,
        'conversation_id': null,
        'closes_on': null,
      });
      await tap(find.text('Abuja'));
      expect(_write(transport.pollWrites.last), [
        '/poll/vote-poll/poll-1/',
        {
          'option_ids': ['poll-1-1'],
        },
      ]);
      expect(find.textContaining('Your vote is in'), findsOneWidget);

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
      await tap(find.text('Add a to-do').first);
      await tester.enterText(find.byType(TextField).last, 'Print banners');
      await tap(find.widgetWithText(TmsButton, 'Save'));
      expect(transport.writes.last['fields'], {
        'title': 'Print banners',
        'column': 'Events',
      });
      expect(
        find.descendant(of: events, matching: find.text('Print banners')),
        findsOneWidget,
      );
      await tap(find.text('Lead & members').last);
      await tap(find.text('Pick a lead'));
      await tap(find.text('Tunde Okafor'));
      expect(find.text('Tunde Okafor'), findsOneWidget);
      await tap(find.widgetWithText(TmsButton, 'Save'));
      expect(transport.writes.last, {
        'module': 'committees',
        'action': 'members',
        'column': 'col-welfare',
        'lead': 'u-tunde',
        'user_ids': ['u-tunde'],
      });

      await tap(find.text('Directory'));
      await tap(find.text('+ Add classmate'));
      // Adding a classmate invites them, in the workspace's Add users sheet.
      expect(find.text('Add users'), findsOneWidget);
      expect(find.text('Work email'), findsOneWidget);
      expect(find.text('Add & send invite'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expectAlumniChrome();
      await tap(find.text('Overview'));
      expect(find.textContaining('Dues of ₦250'), findsOneWidget);
      expect(find.textContaining('Abuja leads'), findsOneWidget);

      // More lists the alumni tools in the class's own words, not the
      // Business ones, and none of the preview workspace switchers.
      await tap(find.text('More'));
      for (final label in [
        'Dues & pledges',
        'Events & projects',
        'Meeting attendance',
        'Performance',
        'Alumni & committees',
        'Exco & roles',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      for (final label in ['Teams', 'Attendance', 'Users']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    },
  );
}

/// A recorded `/poll/` write as a list, so its body compares deeply.
List<Object?> _write((String, Object?) write) => [write.$1, write.$2];

class _DuesTransport implements NetworkCallsRepository {
  bool rejectNext = false;
  bool losePaymentResponse = false;
  final writes = <Map<String, dynamic>>[];
  final pollWrites = <(String, Object?)>[];
  final dues = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[];
  final directory = <Map<String, dynamic>>[];
  final polls = <Map<String, dynamic>>[];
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

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'dues', 'target': '250.00', 'items': dues},
      {'key': 'notices', 'items': notices},
      {'key': 'committees', 'items': _cards, 'columns': columns},
      {'key': 'directory', 'items': directory},
      {'key': 'poll', 'items': const [], 'question': null, 'options': []},
    ],
  };

  Map<String, dynamic> _poll(String id) =>
      polls.singleWhere((poll) => poll['id'] == id);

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
    final payload = switch (path) {
      '/home/get-space/alumni/' => _space,
      '/poll/list-polls/alumni/' => {'items': polls, 'total_pages': 1},
      '/notification/get-unread-count/alumni/' => {'unread': 0},
      '/routine/list-summaries/alumni/' => {
        'items': [
          for (var i = 0; i < 5; i++) {'user_id': 'u-$i', 'submitted': i < 2},
        ],
      },
      '/workspace/my-role/alumni/' => {'role': 'owner'},
      '/workspace/list-members/alumni/' => {
        'items': [
          for (final (id, first) in [('u-ada', 'Ada'), ('u-tunde', 'Tunde')])
            {
              'id': 'm-$id',
              'user': {'id': id, 'first_name': first, 'last_name': 'Okafor'},
              'status': 'active',
              if (id == 'u-ada') 'job_title': 'Treasurer',
            },
        ],
        'total_pages': 1,
      },
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(payload as T);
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
    pollWrites.add((path, null));
    polls.removeWhere((poll) => path == '/poll/delete-poll/${poll['id']}/');
    return ApiResponse.success(null as T);
  }

  /// `/poll/`: create, vote and close, answering with the poll.
  ApiResponse<T> _pollAction<T>(String path, Object? data) {
    pollWrites.add((path, data));
    final body = data as Map<String, dynamic>?;
    if (path == '/poll/create-poll/alumni/') {
      final id = 'poll-${polls.length + 1}';
      polls.insert(0, {
        'id': id,
        'question': body!['question'],
        'options': [
          for (final (i, label) in (body['options'] as List).indexed)
            {'id': '$id-$i', 'label': label, 'votes': 0},
        ],
        'multiple': body['multiple'],
        'closes_on': body['closes_on'],
        'closed': false,
        'my_votes': <String>[],
        'voters': 0,
        'audience': 2,
        'is_owner': true,
        'created_by': {'id': 'member', 'first_name': 'Fixture'},
      });
      return ApiResponse.success(polls.first as T);
    }
    final id = path.split('/')[3];
    final poll = _poll(id);
    if (path.startsWith('/poll/vote-poll/')) {
      final picked = (body!['option_ids'] as List).cast<String>();
      for (final option in (poll['options'] as List).cast<Map>()) {
        final mine = (poll['my_votes'] as List).contains(option['id']);
        option['votes'] =
            (option['votes'] as int) -
            (mine ? 1 : 0) +
            (picked.contains(option['id']) ? 1 : 0);
      }
      if ((poll['my_votes'] as List).isEmpty) poll['voters'] += 1;
      poll['my_votes'] = picked;
    } else {
      poll['closed'] = !(poll['closed'] as bool);
    }
    return ApiResponse.success(poll as T);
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
    expectSync(withToken, isTrue);
    if (path.startsWith('/poll/')) return _pollAction(path, data);
    expectSync(path, '/home/space-action/alumni/');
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
    final fields = request['fields'] as Map<String, dynamic>? ?? const {};
    if (module == 'notices') {
      if (request['action'] == 'remove') {
        notices.removeWhere((n) => n['id'] == request['item']);
      } else {
        notices.add({
          'id': 'notice-${writes.length}',
          ...fields,
          'date': '2026-11-27',
        });
      }
      return ApiResponse.success(_space as T);
    }
    if (module == 'committees') {
      switch (request['action']) {
        case 'add' when fields['column'] != null:
          (columns.singleWhere((c) => c['name'] == fields['column'])['items']
                  as List)
              .add(fields['title']);
        case 'add':
          // Keeps only the name, as a server that ignores lead and members.
          columns.add({
            'id': 'col-${writes.length}',
            'name': fields['title'],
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
        case 'status':
          directory.singleWhere((p) => p['id'] == request['item'])['status'] =
              request['status'];
        case 'remove':
          directory.removeWhere((p) => p['id'] == request['item']);
      }
      return ApiResponse.success(_space as T);
    }
    switch (request['action']) {
      case 'add':
        dues.add({'id': 'due-${writes.length}', 'paid': '0.00', ...fields});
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
