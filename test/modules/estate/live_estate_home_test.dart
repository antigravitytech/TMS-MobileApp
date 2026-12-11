import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/splash_screen.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';
import 'estate_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late ProviderContainer container;
  late EstateTransport transport;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  setUp(() {
    transport = EstateTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const EstateAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [estateWorkspace]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(estateMember);
  });

  /// Unmounts the app and disposes the container, which stops the gate
  /// list's poll timer.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  }

  Future<Future<void> Function(Finder)> start(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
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
    return tap;
  }

  testWidgets('Home shows the prototype’s hero, figures and exco summaries', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    transport
      ..headline = {
        'title': 'Residents’ AGM',
        'date': estateDay(today.add(const Duration(days: 14))),
        'members': 64,
      }
      ..levies.add({
        'id': 'levy-1',
        'title': 'House 1',
        'amount': '100.00',
        'paid': '40.00',
      })
      ..issues.add({'id': 'issue-1', 'title': 'Gate motor', 'status': 'open'})
      ..polls.add({
        'id': 'poll-1',
        'question': 'Card access at the gate?',
        'options': [
          {'id': 'poll-1-0', 'label': 'Yes', 'votes': 3},
          {'id': 'poll-1-1', 'label': 'No', 'votes': 1},
        ],
        'multiple': false,
        'closes_on': null,
        'closed': false,
        'my_votes': <String>[],
        'voters': 4,
        'audience': 64,
        'is_owner': true,
        'created_by': {'id': 'resident', 'first_name': 'Fixture'},
      })
      ..summaries.addAll([
        for (var i = 0; i < 6; i++)
          {'user_id': 'u-$i', 'submitted': i < 3, 'blockers': ''},
      ])
      ..addPass('Mr Okon (plumber)', today, 'expected')
      ..addPass('Aunty Bisi', today, 'inside')
      ..addPass('DHL courier', today.add(const Duration(days: 1)), 'expected')
      ..addPass('Yesterday’s guest', today, 'left');
    final tap = await start(tester);

    expect(find.text('14'), findsOneWidget);
    expect(find.text('Residents’ AGM'), findsOneWidget);
    expect(find.textContaining('64 residents'), findsOneWidget);
    expect(find.text('Levies of ₦600 · 1 owing'), findsOneWidget);
    expect(find.text('Gate passes today and soon'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Facility issues open'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('Card access at the gate?'), findsOneWidget);
    expect(find.text('3 of 6 exco sent today’s summary'), findsOneWidget);

    // The header and bar match Alumni and Church.
    for (final label in ['My tasks', 'Chat', 'Review', 'More']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    await tap(find.text('Card access at the gate?'));
    expect(find.text('Ask everyone and see the results live.'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('More'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('Quick add has the six actions and reports an assigned issue', (
    tester,
  ) async {
    final tap = await start(tester);
    await tap(find.byTooltip('Quick add'));
    for (final action in [
      'New task',
      'New poll',
      'Post notice',
      'Record levy',
      'Report an issue',
      'New gate pass',
    ]) {
      expect(find.text(action), findsOneWidget);
    }
    await tap(find.text('Report an issue'));
    expect(find.text('What’s wrong? *'), findsOneWidget);
    final report = find.widgetWithText(TmsButton, 'Report issue');
    await tap(report);
    expect(find.text('Describe the issue.'), findsOneWidget);
    expect(transport.writes, isEmpty);
    await tester.enterText(find.byType(TextField).first, 'Gate motor');
    await tap(find.text('Pick someone'));
    await tap(find.text('Tunde Obi'));
    await tester.enterText(find.byType(TextField).last, 'Grinding noise');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap(report);
    expect(transport.writes.single, {
      'module': 'issues',
      'action': 'add',
      'fields': {
        'title': 'Gate motor',
        'owner': 'u-tunde',
        'note': 'Grinding noise',
      },
    });

    await tap(find.text('Facility issues'));
    expect(find.text('Gate motor'), findsOneWidget);
    expect(find.text('Assigned to: Tunde Obi'), findsOneWidget);
    await tap(find.byTooltip('Remove'));
    await tap(find.text('Remove').last);
    expect(transport.issues, isEmpty);
    await finish(tester);
  });

  testWidgets('Levies take residents, as on the web, and More matches the '
      'web sidebar', (tester) async {
    final tap = await start(tester);
    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Record levy'));
    expect(find.text('House / flat'), findsOneWidget);
    expect(find.text('Already paid (₦)'), findsOneWidget);
    await tap(find.text('Pick members'));
    await tap(find.text('Ada Obi'));
    await tap(find.text('Done'));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '250');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(TmsButton, 'Save'));
    expect(transport.writes.single['fields'], {
      'title': 'Ada Obi',
      'member': 'u-ada',
      'amount': '250.00',
      'paid': '0.00',
    });

    await tap(find.text('Levies'));
    expect(find.text('Ada Obi'), findsOneWidget);
    await tap(find.byTooltip('Remove'));
    await tap(find.text('Remove').last);
    expect(transport.levies, isEmpty);

    await tap(find.text('More'));
    for (final label in [
      'Levies',
      'Gate passes',
      'Facility issues',
      'Notices',
      'Poll',
      'Estate projects',
      'Shift attendance',
      'Residents',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await finish(tester);
  });
}
