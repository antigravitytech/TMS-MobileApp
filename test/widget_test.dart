import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/workspace_repository.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/shared/design/design_widgets.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_chip.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/l10n/app_localization_delegates.dart';
import 'package:sabi_pipu_tms/l10n/network_failure_localization.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/welcome_screen.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/workspace_preview.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'native_route_checks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _TestLocaleLoader localeLoader;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final english = await const RootBundleAssetLoader().load(
      'assets/translations',
      const Locale('en'),
    );
    localeLoader = _TestLocaleLoader(english!);
  });

  _registerRouteTests(() => localeLoader);

  testWidgets('a native review swipe updates the workspace approval queue', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        workspaceRepositoryProvider.overrideWithValue(
          const LiveWorkspaceRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: localeLoader),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.approvals.name),
    ]);
    await tester.pumpAndSettle();
    final initial = container.read(workspacePreviewProvider).reviewQueue.first;
    await tester.drag(find.text(initial.title), const Offset(210, 0));
    await tester.pumpAndSettle();
    // The swipe asks for an optional closing comment before approving.
    expect(find.text('Closing comment (optional)'), findsOneWidget);
    await tester.tap(find.widgetWithText(TmsButton, 'Approve'));
    await tester.pumpAndSettle();
    expect(
      container.read(workspacePreviewProvider).approved,
      contains(initial.id),
    );
    expect(find.textContaining('Approved · +20 pts for'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('review filters open a picker instead of stepping', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        workspaceRepositoryProvider.overrideWithValue(
          const LiveWorkspaceRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: localeLoader),
      ),
    );
    await tester.pump();
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.approvals.name),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Oldest first'));
    await tester.pumpAndSettle();
    // The sheet lists both orders; nothing changed yet.
    expect(find.text('Sort reviews'), findsOneWidget);
    expect(find.text('Newest first'), findsOneWidget);
    expect(find.text('Oldest first'), findsNWidgets(2));
    await tester.tap(find.text('Newest first'));
    await tester.pumpAndSettle();
    expect(find.text('Sort reviews'), findsNothing);
    expect(find.text('Newest first'), findsOneWidget);
    expect(find.text('Oldest first'), findsNothing);

    await tester.tap(find.text('Everyone'));
    await tester.pumpAndSettle();
    expect(find.text('Show reviews from'), findsOneWidget);
    // Dismissing keeps the current choice.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Everyone'), findsOneWidget);

    await tester.tap(find.text('All projects'));
    await tester.pumpAndSettle();
    expect(find.text('Show reviews in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Family school adds homework from the design sheet', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.more,
    );
    await _selectWorkspace(tester, container, 'family');
    await _tapText(tester, 'School');
    await tester.tap(find.byTooltip('Add to school'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Fractions worksheet, page 14'),
      'Maths worksheet',
    );
    // Close the keyboard as a person would, so the focused title field
    // stops scrolling the sheet back to its caret.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Save');
    final saved = container
        .read(localWorkspacesProvider)
        .requireValue
        .active!
        .items(WorkspaceSection.school);
    expect(saved.map((r) => r.title), contains('Maths worksheet'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Individual invoices are made on the web, not in the app', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.more,
    );
    final switching = container
        .read(localWorkspacesProvider.notifier)
        .select('individual');
    await tester.pumpAndSettle();
    await switching;
    // Completes only when the page closes, so it isn't awaited.
    container.read(routerConfigProvider).pushPath('/workspace/plan/invoices');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New invoice'));
    await tester.pumpAndSettle();
    expect(find.text('Create invoices on the web'), findsOneWidget);
    await _tapText(tester, 'Got it');
    expect(find.text('Create invoices on the web'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Individual proposals are made on the web, not in the app', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.more,
    );
    final switching = container
        .read(localWorkspacesProvider.notifier)
        .select('individual');
    await tester.pumpAndSettle();
    await switching;
    container
        .read(routerConfigProvider)
        .pushPath('/workspace/plan?section=proposals');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New proposal'));
    await tester.pumpAndSettle();
    expect(find.text('Create proposals on the web'), findsOneWidget);
    await _tapText(tester, 'Got it');
    expect(find.text('Create proposals on the web'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Special event RSVPs update seating and the overview', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.home,
    );
    await _selectWorkspace(tester, container, 'event');
    await _tapText(tester, 'Guest list');
    expect(find.text('Check-in at the door'), findsOneWidget);
    expect(find.text('Import list'), findsOneWidget);
    await _tapText(tester, 'Seating');
    expect(
      find.text('Tap a guest, then tap the table to seat them.'),
      findsOneWidget,
    );
    await _tapText(tester, 'Overview');
    expect(find.text('RSVP progress'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each Specials type has its own tools on a compact screen', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.home,
    );
    tester.view.physicalSize = const Size(960, 1920);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final workspaces = container.read(localWorkspacesProvider.notifier);
    const sections = {
      WorkspaceKind.event: 'Guest list',
      WorkspaceKind.church: 'Services',
      WorkspaceKind.alumni: 'Dues & pledges',
      WorkspaceKind.estate: 'Levies',
      WorkspaceKind.committee: 'Meetings',
      WorkspaceKind.club: 'Sessions',
    };

    for (final kind in WorkspaceKind.specials) {
      await workspaces.select(kind.name);
      await tester.pumpAndSettle();
      await _tapText(tester, sections[kind]!);
      expect(find.text('Nothing here yet'), findsOneWidget, reason: kind.name);
      expect(tester.takeException(), isNull, reason: kind.name);
      await _tapText(tester, 'Home');
    }
    await workspaces.select(WorkspaceKind.business.name);
    await tester.pumpAndSettle();
    expect(find.text('Good morning, Chioma'), findsOneWidget);
    expect(find.text('Approvals'), findsOneWidget);
  });

  testWidgets(
    'locale changes update the UI and missing copy falls back to English',
    (tester) async {
      const english = Locale('en');
      const french = Locale('fr');
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [english, french],
          startLocale: french,
          fallbackLocale: english,
          useFallbackTranslations: true,
          saveLocale: false,
          path: 'assets/translations',
          assetLoader: localeLoader,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: appLocalizationDelegates(context),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      Text(context.tr('common.today')),
                      Text(context.plural('tasks.days_overdue', 2)),
                      Text(
                        NetworkFailureType.unauthorized.localizedMessage(
                          context,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.setLocale(english),
                        child: const Text('EN'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aujourd’hui'), findsOneWidget);
      expect(find.text('2 days overdue'), findsOneWidget);
      expect(
        find.text('Your session has expired. Please sign in again.'),
        findsOneWidget,
      );

      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Aujourd’hui'), findsNothing);
    },
  );

  testWidgets('screens with dates render in languages intl lacks', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.home,
    );
    final localization = EasyLocalization.of(
      tester.element(find.byType(Scaffold).first),
    )!;
    await localization.setLocale(const Locale('yo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final route in [
      TmsRoute.tasks,
      TmsRoute.attendance,
      TmsRoute.settings,
    ]) {
      await container.read(routerConfigProvider).replaceAll([
        NamedRoute(route.name),
      ]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route.name);
    }
    await localization.setLocale(const Locale('en'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('another language shows an English shortcut on every screen', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.home,
    );
    final shortcut = find.bySemanticsLabel(RegExp('^English\\.'));
    expect(shortcut, findsNothing);
    final localization = EasyLocalization.of(
      tester.element(find.byType(Scaffold).first),
    )!;
    await localization.setLocale(const Locale('yo'));
    await tester.pumpAndSettle();
    expect(shortcut, findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    // The label tucks into a small tab after a few seconds.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsNothing);
    expect(find.text('EN'), findsOneWidget);
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.tasks.name),
    ]);
    await tester.pumpAndSettle();
    expect(shortcut, findsOneWidget);
    bool tabIgnored() => tester
        .widget<IgnorePointer>(
          find
              .ancestor(
                of: find.text('EN'),
                matching: find.byType(IgnorePointer),
              )
              .first,
        )
        .ignoring;
    expect(tabIgnored(), isFalse);
    // Dialogs and sheets keep the tab out of their way.
    showDialog<void>(
      context: tester.element(find.byType(Scaffold).last),
      builder: (_) => const AlertDialog(content: Text('Fixture dialog')),
    );
    await tester.pumpAndSettle();
    expect(tabIgnored(), isTrue);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tabIgnored(), isFalse);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Hausa'), findsOneWidget);
    // On the Language page itself the tab steps aside.
    expect(tabIgnored(), isTrue);
    await tester.tap(find.textContaining('English').first);
    await tester.pumpAndSettle();
    expect(localization.locale, const Locale('en'));
    expect(shortcut, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('language screen lists, filters and selects languages', (
    tester,
  ) async {
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.language);
    expect(find.text('Hausa'), findsOneWidget);
    expect(find.textContaining('Nigerian Pidgin'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'igbo');
    await tester.pumpAndSettle();
    expect(find.text('Hausa'), findsNothing);
    await tester.tap(find.textContaining('Asụsụ Igbo'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(TextField));
    expect(EasyLocalization.of(context)!.locale, const Locale('ig'));
    await EasyLocalization.of(context)!.setLocale(const Locale('en'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('profile and settings render the mock account', (tester) async {
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.profile);
    expect(find.text('Ibrahim Musa'), findsOneWidget);
    expect(find.text('4 direct reports'), findsOneWidget);
    expect(find.text('Level 2'), findsOneWidget);
    expect(find.text('3 of 5'), findsOneWidget);
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.settings);
    expect(
      find.text('23 November · colleagues see day and month'),
      findsOneWidget,
    );
    final footer = find.text('Sabi Pipu TMS · Acme Group');
    await tester.scrollUntilVisible(
      footer,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(footer, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('each settings page opens and renders its copy', (tester) async {
    final pages = {
      TmsRoute.profileSettings: ['Upload photo', 'Department'],
      TmsRoute.securitySettings: ['Update password', 'Send confirmation link'],
      TmsRoute.birthdaySettings: ['Colleagues will see 23 November'],
      TmsRoute.notificationSettings: ['A task is assigned to me'],
      TmsRoute.alertSettings: ['Play sounds', 'Mentions'],
      TmsRoute.blockedPeople: ['Tunde Bakare', 'Unblock'],
    };
    for (final MapEntry(key: route, value: texts) in pages.entries) {
      await _openWorkspaceApp(tester, localeLoader, route);
      for (final text in texts) {
        expect(find.text(text).first, findsOneWidget, reason: route.name);
      }
      expect(tester.takeException(), isNull, reason: route.name);
    }
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.blockedPeople);
    await tester.tap(find.text('Unblock').first);
    await tester.pumpAndSettle();
    expect(find.text('Tunde Bakare is unblocked'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Tunde Bakare'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('project card buttons open the project on that tab', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.projects,
    );
    Future<void> button(String label) async {
      await tester.tap(find.widgetWithText(OutlinedButton, label).first);
      await tester.pumpAndSettle();
    }

    await button('Files');
    expect(find.text('Files and evidence'), findsOneWidget);
    expect(find.text('Customer Portal Revamp'), findsOneWidget);
    await container.read(routerConfigProvider).maybePop();
    await tester.pumpAndSettle();
    await button('Tasks');
    expect(container.read(routerConfigProvider).topRoute.name, 'project');
    await container.read(routerConfigProvider).maybePop();
    await tester.pumpAndSettle();
    await button('People');
    expect(find.textContaining(RegExp(r'^\d+ members$')), findsOneWidget);
    expect(find.text('PM'), findsOneWidget);

    // Add a workspace member from the sheet.
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add members'), findsOneWidget);
    await tester.tap(find.text('Ngozi Adeyemi'));
    await tester.pumpAndSettle();
    expect(find.text('Added'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final row = find.text('Ngozi Adeyemi');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(row, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the new project wizard publishes a plan from a template', (
    tester,
  ) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.newProject,
    );
    Future<void> next() async {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Outcome'), findsOneWidget);
    await next();
    expect(find.text('Give the project a name'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Lagos outreach');
    await next();
    expect(find.text('Start blank'), findsOneWidget);
    await tester.tap(find.text('Event / community outreach'));
    await tester.pumpAndSettle();
    await next();
    expect(find.text('Level of detail'), findsOneWidget);
    await next();
    expect(find.text('Who plays each role?'), findsOneWidget);
    await next();
    expect(find.text('Lagos outreach'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
    await tester.tap(find.text('Publish plan'));
    await tester.pumpAndSettle();
    expect(container.read(routerConfigProvider).topRoute.name, 'project');
    expect(find.text('Lagos outreach'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a team opens its page with lanes and tabs', (tester) async {
    final container = await _openWorkspaceApp(
      tester,
      localeLoader,
      TmsRoute.teams,
    );
    await tester.tap(find.text('Tech Team'));
    await tester.pumpAndSettle();
    expect(container.read(routerConfigProvider).topRoute.name, 'team');
    expect(find.text('FRONTEND'), findsOneWidget);
    expect(find.text('Amaka Eze'), findsOneWidget);
    expect(find.text('Frontend Engineer'), findsOneWidget);

    // The lead moves Amaka to QA.
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Amaka Eze'),
          matching: find.byType(DesignCard),
        ),
        matching: find.byType(OutlinedButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA').last);
    await tester.pumpAndSettle();
    expect(find.text('FRONTEND'), findsNothing);

    final metrics = find.text('Metrics');
    await tester.scrollUntilVisible(
      metrics,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(metrics);
    await tester.pumpAndSettle();
    expect(find.text('On-time rate'), findsOneWidget);
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    expect(find.text('webhook-retry-tests.pdf'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('search finds the reference task after typing', (tester) async {
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.search);
    expect(find.text('Customer Portal Revamp'), findsOneWidget);
    expect(find.text('TK-190'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'webhook');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('TK-142 · Submitted · Round 2'), findsOneWidget);
    expect(find.text('Customer Portal Revamp'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('more shows my name, status and unread count', (tester) async {
    await _openWorkspaceApp(tester, localeLoader, TmsRoute.more);
    expect(find.text('Chioma Okafor'), findsOneWidget);
    expect(find.textContaining('In a meeting'), findsOneWidget);
    final unread = find.widgetWithText(TmsChip, '6');
    await tester.scrollUntilVisible(
      unread,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(unread, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}

Future<ProviderContainer> _openWorkspaceApp(
  WidgetTester tester,
  AssetLoader loader,
  TmsRoute route,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      workspaceRepositoryProvider.overrideWithValue(
        const LiveWorkspaceRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TmsApp(assetLoader: loader),
    ),
  );
  await tester.pump();
  await container.read(routerConfigProvider).replaceAll([
    NamedRoute(route.name),
  ]);
  await tester.pumpAndSettle();
  return container;
}

/// Makes [id] the active workspace, as the workspace picker did from More.
Future<void> _selectWorkspace(
  WidgetTester tester,
  ProviderContainer container,
  String id,
) async {
  final switching = container.read(localWorkspacesProvider.notifier).select(id);
  await tester.pumpAndSettle();
  await switching;
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final matches = find.text(label);
  if (matches.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      matches,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  final target = matches.last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

class _TestLocaleLoader extends AssetLoader {
  const _TestLocaleLoader(this.english);

  final Map<String, dynamic> english;

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    if (locale.languageCode == 'fr') {
      return {
        'common': {'today': 'Aujourd’hui'},
      };
    }
    return english;
  }
}
