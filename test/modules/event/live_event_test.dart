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
import 'package:sabi_pipu_tms/modules/event/application/event_board.dart';
import 'package:sabi_pipu_tms/modules/event/application/event_space.dart';
import 'package:sabi_pipu_tms/modules/event/application/event_vendor_board.dart';
import 'package:sabi_pipu_tms/modules/event/application/live_event_programme.dart';
import 'package:sabi_pipu_tms/modules/event/domain/event_programme_item.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_chip.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_text_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

part 'event_fixture_transport.dart';
part 'event_seating_cases.dart';
part 'event_vendor_cases.dart';
part 'event_programme_cases.dart';
part 'event_home_cases.dart';
part 'event_guest_cases.dart';

final _event = AccountWorkspace.fromJson({
  'id': 'event',
  'kind': 'specials',
  'subtype': 'event',
  'name': 'Fixture wedding',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'u-me',
  email: 'event@example.test',
  firstName: 'Fixture',
  lastName: 'Planner',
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
  late _EventTransport transport;
  final provider = eventSpaceProvider(_event.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  setUp(() {
    transport = _EventTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(
            source: DataSource.live,
            publicWebUrl: 'https://web.example.test',
          ),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_event]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_member);
  });

  Future<EventSpace> ready() async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  List<WorkspaceRecord> guests() => container
      .read(provider)
      .requireValue
      .snapshot
      .workspace
      .items(WorkspaceSection.guests)
      .toList();

  test('maps guests and RSVPs from the planner', () async {
    await ready();
    final byName = {for (final g in guests()) g.title: g};
    expect(byName['Mr & Mrs Okafor']!.status, WorkspaceStatus.confirmed);
    expect(byName['Mr & Mrs Okafor']!.duration, 2);
    expect(byName['Chinwe Eke']!.status, WorkspaceStatus.notInvited);
    expect(byName['Tunde']!.status, WorkspaceStatus.pending);
  });

  test('saves event details with naira numbers and cleared fields', () async {
    final space = await ready();
    Future<void> save({
      String name = 'Chinwe & Dayo',
      String time = '14:00',
      String capacity = '300',
      String budget = '8500000',
    }) => space.updateDetails(
      name: name,
      hosts: ' The Okafors ',
      date: DateTime(2026, 12, 19),
      startTime: time,
      venue: 'Eko Hall',
      address: '',
      dressCode: 'Aso-ebi',
      capacity: capacity,
      budget: budget,
      rsvpDeadline: DateTime(2026, 12, 1),
      description: '',
    );
    await expectLater(save(name: ' '), throwsA(EventInputError.name));
    await expectLater(save(time: '2pm'), throwsA(EventInputError.time));
    await expectLater(save(capacity: '-1'), throwsA(EventInputError.capacity));
    await expectLater(save(budget: 'abc'), throwsA(EventInputError.budget));
    await save(budget: '8,500,000.50');
    expect(transport.lastPut, {
      'name': 'Chinwe & Dayo',
      'hosts': 'The Okafors',
      'date': '2026-12-19',
      'start_time': '14:00',
      'venue': 'Eko Hall',
      'address': null,
      'dress_code': 'Aso-ebi',
      'capacity': 300,
      'budget': 8500000.5,
      'rsvp_deadline': '2026-12-01',
      'description': null,
    });
    expect(
      container.read(provider).requireValue.snapshot.event['hosts'],
      'The Okafors',
    );
  });

  test('imports guests, records replies and refuses a stale guest', () async {
    final space = await ready();
    await expectLater(
      space.importGuests('Ada, ada@mail.com, 0'),
      throwsA(EventInputError.guests),
    );
    await space.importGuests(
      ' Ada Bello, ada@mail.com, 2 \n\nBola, +2348000000001',
    );
    expect(transport.lastPost, {
      'text': 'Ada Bello, ada@mail.com, 2\nBola, +2348000000001',
    });
    expect(guests().map((g) => g.title), contains('Ada Bello'));

    final chinwe = guests().singleWhere((g) => g.title == 'Chinwe Eke');
    await space.invite(chinwe);
    expect(transport.lastPost, {
      'action': 'invite',
      'guest_ids': [chinwe.id],
    });
    await space.setRsvp(chinwe, 'attending');
    expect(transport.lastPost, {
      'action': 'set_rsvp',
      'guest_ids': [chinwe.id],
      'rsvp': 'attending',
    });
    expect(
      guests().singleWhere((g) => g.id == chinwe.id).status,
      WorkspaceStatus.confirmed,
    );
    await expectLater(
      space.setRsvp(chinwe, 'yes'),
      throwsA(EventInputError.rsvp),
    );

    final tunde = guests().singleWhere((g) => g.title == 'Tunde');
    transport.guests.singleWhere((g) => g['id'] == tunde.id)['name'] =
        'Tunde Bakare';
    await expectLater(
      space.removeGuest(tunde),
      throwsA(EventInputError.changed),
    );
    final fresh = guests().singleWhere((g) => g.id == tunde.id);
    await space.removeGuest(fresh);
    expect(transport.guests.any((g) => g['id'] == tunde.id), isFalse);
  });

  testWidgets('shows details and records a reply from the guest list', (
    tester,
  ) async {
    transport.event['tables'] = [
      {
        'id': 't1',
        'name': 'Table 1',
        'seats': 4,
        'shape': 'round',
        'x': 50,
        'y': 50,
      },
    ];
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
    for (var i = 0; i < 20 && splash.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(splash);
    await tap(find.text('Guest list').first);
    expect(find.text('Check-in at the door'), findsOneWidget);
    expect(find.text('Share RSVP link'), findsNothing);
    await tap(find.textContaining('Chinwe Eke', findRichText: true));
    await tap(find.widgetWithText(DesignButton, 'Attending'));
    expect(transport.lastPost?['action'], 'set_rsvp');
    await tap(find.text('Check-in at the door'));
    final guest = find.byKey(const ValueKey('g-2'));
    await tap(guest);
    expect(transport.lastPost, {
      'action': 'check_in',
      'guest_ids': ['g-2'],
    });
    expect(find.text('Checked in'), findsOneWidget);
    await tap(guest);
    expect(transport.lastPost?['undo'], isTrue);
    await tap(find.text('Seating').first);
    expect(find.text('Add table'), findsOneWidget);
    expect(find.text('Auto-seat'), findsNothing);
    await tap(find.text('Mr & Mrs Okafor ×2'));
    await tap(find.widgetWithText(ActionChip, 'Table 1'));
    expect(transport.lastPost?['table_id'], 't1');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Unassign seat'));
    expect(transport.lastPost?['table_id'], isNull);
    // Overview goes back to Home, where the hero edits the details.
    await tap(find.text('Overview').first);
    // In the header and the hero.
    expect(find.text('Chinwe & Dayo\'s Wedding'), findsNWidgets(2));
    expect(find.text('Seats confirmed'), findsOneWidget);
    expect(find.text('Share invite'), findsOneWidget);
    await tap(find.byTooltip('Edit event details'));
    expect(find.text('Save details'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
  _testSeating(ready, guests, () => transport, () => container);
  _testVendors(() => (container, transport, catalog));
  _testProgramme(() => (container, transport, catalog));
  _testHome(() => (container, transport, catalog));
  _testGuests(() => (container, transport, catalog));
}
