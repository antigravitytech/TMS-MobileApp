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
import 'package:sabi_pipu_tms/modules/church/application/church_controller.dart';
import 'package:sabi_pipu_tms/modules/church/application/church_services.dart';
import 'package:sabi_pipu_tms/modules/church/data/church_repository.dart';
import 'package:sabi_pipu_tms/modules/church/domain/church_care.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

final _church = AccountWorkspace.fromJson({
  'id': 'church',
  'kind': 'specials',
  'subtype': 'church',
  'name': 'Fixture chapel',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'u-me',
  email: 'church@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _member;
}

enum _Role { manager, leader, member }

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  final provider = churchServicesProvider(_church.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  (ProviderContainer, _CareTransport) open(_Role role) {
    final transport = _CareTransport(role);
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_church]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
    return (container, transport);
  }

  Future<ChurchSpace> ready(ProviderContainer container) async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  ChurchSnapshot snap(ProviderContainer c) =>
      c.read(provider).requireValue.snapshot;

  test('parses units, prayers and first-timers for the screens', () async {
    final (container, _) = open(_Role.manager);
    await ready(container);
    final s = snap(container);
    final choir = s.units.singleWhere((u) => u.name == 'Choir');
    expect(choir.ledBy('u-me'), isTrue);
    final record = choir.toRecord(
      {'u-me': 'Fixture Member', 'u-dayo': 'Dayo Bello'},
      'u-me',
      DateTime(2000),
    );
    expect(record.fields['me'], 'lead');
    expect(record.fields['members'], 'Fixture Member\nDayo Bello');
    expect(record.fields['urgent'], 'Rehearsal moved to 5pm');
    expect(record.fields['next'], 'Robes · Dayo Bello');
    expect(s.prayers.map((p) => p.title), ['Healing for mum', 'Exams']);
    expect(s.prayers.last.flag('private'), isTrue);
    final timer = churchFirstTimerRecord(s.firstTimers.single, {
      'u-dayo': 'Dayo Bello',
    })!;
    expect(timer.stage, 1);
    expect(timer.fields['followsUp'], 'Dayo Bello');
  });

  test(
    'a member shares, prays and follows up through the designed actions',
    () async {
      final (container, transport) = open(_Role.member);
      await ready(container);
      expect(snap(container).prayers.map((p) => p.title), ['Healing for mum']);
      final actions = container.read(
        churchControllerProvider((_church.id, ChurchTab.prayer)).notifier,
      );
      actions.togglePastorsOnly();
      expect(await actions.sharePrayer(' New job ', 'Fixture Member'), isTrue);
      expect(transport.last, {
        'action': 'add_prayer',
        'text': 'New job',
        'private': true,
        'anonymous': false,
        'name': 'Fixture Member',
      });
      final mum = snap(container).prayers.first;
      expect(await actions.togglePraying(mum), isTrue);
      expect(transport.last, {'action': 'pray', 'id': mum.id});

      final row = snap(container).firstTimers.single;
      final timer = churchFirstTimerRecord(row, const {})!;
      expect(await actions.advance(timer, 'Fixture Member'), isTrue);
      expect(transport.posts.reversed.take(1).single, {
        'action': 'first_timer_stage',
        'id': timer.id,
        'stage': 'visited',
      });
      expect(
        await actions.addFirstTimer((
          name: ' Kemi ',
          phone: ' 0803 ',
          email: '',
          cameWith: 'Dayo',
          firstVisit: DateTime(2030, 1, 5),
          interest: '',
        )),
        isTrue,
      );
      final added = transport.last?['first_timer'] as Map;
      expect(added['name'], 'Kemi');
      expect(added['phone'], '0803');
      expect(added['came_with'], 'Dayo');
      expect(added['first_visit'], '2030-01-05');
      expect(added.containsKey('email'), isFalse);

      final choir = snap(container).units.singleWhere((u) => u.name == 'Choir');
      final space = container.read(provider.notifier);
      await expectLater(
        space.postUnitNotice(choir, 'Hello', false),
        throwsA(isA<AccountFailure>()),
      );
    },
  );

  test('a unit leader posts to their own unit only', () async {
    final (container, transport) = open(_Role.leader);
    final space = await ready(container);
    expect(snap(container).canManage, isFalse);
    final choir = snap(container).units.singleWhere((u) => u.name == 'Choir');
    await space.postUnitNotice(choir, ' Wear white ', true);
    expect(transport.last, {
      'action': 'unit_notice',
      'id': choir.id,
      'text': 'Wear white',
      'urgent': true,
    });
    await space.addDuty(
      choir,
      date: DateTime(2030, 1, 5),
      duty: 'Sound check',
      personId: 'u-dayo',
    );
    expect(transport.last, {
      'action': 'add_duty',
      'id': choir.id,
      'date': '2030-01-05',
      'duty': 'Sound check',
      'person_id': 'u-dayo',
    });
    final ushers = snap(container).units.singleWhere((u) => u.name == 'Ushers');
    await expectLater(
      space.postUnitNotice(ushers, 'Hi', false),
      throwsA(isA<AccountFailure>()),
    );
    await expectLater(
      space.setUnitMembers(choir, 'u-me', const []),
      throwsA(isA<AccountFailure>()),
    );
  });

  test('a manager sets up units and keeps the leader a member', () async {
    final (container, transport) = open(_Role.manager);
    final space = await ready(container);
    await space.saveUnit(name: ' Media ', meets: 'Saturdays');
    expect(transport.last, {
      'action': 'save_unit',
      'name': 'Media',
      'meets': 'Saturdays',
    });
    final ushers = snap(container).units.singleWhere((u) => u.name == 'Ushers');
    await space.setUnitMembers(ushers, 'u-dayo', const ['u-me']);
    expect(transport.last, {
      'action': 'unit_members',
      'id': ushers.id,
      'leader_id': 'u-dayo',
      'member_ids': ['u-me', 'u-dayo'],
    });
    final choir = snap(container).units.singleWhere((u) => u.name == 'Choir');
    await space.removeDuty(choir, choir.duties.single.id);
    expect(transport.last?['action'], 'remove_duty');
    transport.units.singleWhere((u) => u['name'] == 'Media')['name'] = 'AV';
    final media = snap(container).units.singleWhere((u) => u.name == 'Media');
    await expectLater(
      space.deleteUnit(media),
      throwsA(ChurchInputError.changed),
    );
  });

  for (final role in _Role.values) {
    testWidgets('units show tools only to their ${role.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final (container, _) = open(role);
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
      await tap(find.text('Units').first);
      expect(find.text('Choir'), findsOneWidget);
      expect(find.text('Rehearsal moved to 5pm'), findsOneWidget);
      expect(find.text('Post announcement'), switch (role) {
        _Role.manager => findsNWidgets(2),
        _Role.leader => findsOneWidget,
        _Role.member => findsNothing,
      });
      expect(
        find.text('+ Add unit'),
        role == _Role.manager ? findsOneWidget : findsNothing,
      );
      await tap(find.text('Prayer requests').first);
      expect(find.text('Healing for mum'), findsOneWidget);
      final exams = find.text('Exams');
      // Dayo's private request: only admins (and Dayo) see it.
      if (role != _Role.manager) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(exams, findsNothing);
      } else {
        await tester.scrollUntilVisible(
          exams,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(exams, findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });
  }
}

class _CareTransport implements NetworkCallsRepository {
  _CareTransport(this.role);

  final _Role role;
  final posts = <Map<String, dynamic>>[];
  Map<String, dynamic>? get last => posts.lastOrNull;

  /// The signed-in user leads the Choir unless they're an ordinary member.
  late final units = <Map<String, dynamic>>[
    {
      'id': 'unit-choir',
      'name': 'Choir',
      'meets': 'Thursdays',
      'leader_id': role == _Role.member ? 'u-dayo' : 'u-me',
      'member_ids': ['u-me', 'u-dayo'],
      'notices': <Map<String, dynamic>>[
        {'id': 'n-1', 'text': 'Rehearsal moved to 5pm', 'urgent': true},
      ],
      'duties': <Map<String, dynamic>>[
        {
          'id': 'd-1',
          'date': '2099-01-01',
          'duty': 'Robes',
          'person_id': 'u-dayo',
        },
      ],
    },
    {
      'id': 'unit-ushers',
      'name': 'Ushers',
      'leader_id': 'u-dayo',
      'member_ids': ['u-dayo'],
      'notices': <Map<String, dynamic>>[],
      'duties': <Map<String, dynamic>>[],
    },
  ];
  final prayers = <Map<String, dynamic>>[
    {
      'id': 'p-1',
      'text': 'Healing for mum',
      'name': 'Dayo',
      'author_id': 'u-dayo',
      'private': false,
      'praying': 2,
      'i_pray': false,
    },
    {
      'id': 'p-2',
      'text': 'Exams',
      'author_id': 'u-dayo',
      'private': true,
      'praying': 0,
    },
  ];
  final firstTimers = <Map<String, dynamic>>[
    {
      'id': 'ft-1',
      'name': 'Kunle',
      'first_visit': '2026-11-15',
      'stage': 'contacted',
      'follow_up_id': 'u-dayo',
    },
  ];

  bool get _manager => role == _Role.manager;

  Map<String, dynamic> get _church => {
    'name': 'Fixture chapel',
    'services': [],
    'funds': [],
    'giving': [],
    'pledges': [],
    'units': units,
    // Private prayers only for admins and their authors.
    'prayers': [
      for (final p in prayers)
        if (p['private'] != true || _manager || p['author_id'] == 'u-me') p,
    ],
    'first_timers': firstTimers,
    'can_manage': _manager,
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
      '/church/get-church/church/' => _church,
      '/workspace/list-members/church/' => {
        'items': [
          {
            'user': {
              'id': 'u-me',
              'first_name': 'Fixture',
              'last_name': 'Member',
            },
          },
          {
            'user': {
              'id': 'u-dayo',
              'first_name': 'Dayo',
              'last_name': 'Bello',
            },
          },
        ],
        'total_pages': 1,
      },
      '/notification/get-unread-count/church/' => {'unread': 0},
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
    final request = Map<String, dynamic>.from(data as Map);
    posts.add(request);
    final action = request['action'] as String;
    Map<String, dynamic>? unit() =>
        units.where((u) => u['id'] == request['id']).firstOrNull;
    final leadsUnit = unit()?['leader_id'] == 'u-me';
    final allowed = switch (action) {
      'save_unit' || 'delete_unit' || 'unit_members' => _manager,
      'unit_notice' ||
      'remove_unit_notice' ||
      'add_duty' ||
      'remove_duty' => _manager || leadsUnit,
      _ => true,
    };
    if (!allowed) {
      return ApiResponse<T>.error(
        'Only church admins or the unit leader can do that.',
        statusCode: 403,
        failureType: NetworkFailureType.forbidden,
      );
    }
    switch (action) {
      case 'add_prayer':
        prayers.add({
          'id': 'p-${prayers.length + 1}',
          ...request,
          'author_id': 'u-me',
        });
      case 'pray':
        final p = prayers.singleWhere((p) => p['id'] == request['id']);
        p['i_pray'] = p['i_pray'] != true;
      case 'first_timer_stage':
        firstTimers.singleWhere((f) => f['id'] == request['id'])['stage'] =
            request['stage'];
      case 'add_first_timer':
        firstTimers.add({
          'id': 'ft-${firstTimers.length + 1}',
          ...(request['first_timer'] as Map<String, dynamic>),
        });
      case 'save_unit':
        units.add({'id': 'unit-${units.length}', ...request});
      case 'unit_members':
        unit()!['member_ids'] = request['member_ids'];
        unit()!['leader_id'] = request['leader_id'];
      case 'unit_notice':
        (unit()!['notices'] as List).add({
          'id': 'n-${posts.length}',
          'text': request['text'],
          'urgent': request['urgent'],
        });
      case 'add_duty':
        (unit()!['duties'] as List).add({
          'id': 'd-${posts.length}',
          'date': request['date'],
          'duty': request['duty'],
          'person_id': request['person_id'],
        });
      case 'remove_duty':
        (unit()!['duties'] as List).removeWhere(
          (d) => d['id'] == request['duty_id'],
        );
    }
    return ApiResponse.success(_church as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
