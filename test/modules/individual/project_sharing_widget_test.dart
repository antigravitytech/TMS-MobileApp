import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/invite_email_field.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';
import 'support/project_sharing_fixture.dart';

void main() {
  Future<ProviderContainer> start(
    WidgetTester tester,
    SharingTransport transport, {
    String path = '/workspace/plan?section=clients',
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late EnglishCatalog catalog;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      await EasyLocalization.ensureInitialized();
      catalog = await EnglishCatalog.preload();
    });
    final container = sharingContainer(transport);
    final router = AppRouter(liveDestination: () => TmsRoute.account);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          fallbackLocale: const Locale('en'),
          path: 'assets/translations',
          saveLocale: false,
          assetLoader: catalog,
          child: Builder(
            builder: (context) => MaterialApp.router(
              theme: TmsTheme.dark,
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              routerConfig: router.config(
                deepLinkBuilder: (_) => DeepLink.path(path),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('project picker opens a real invite form from Clients', (
    tester,
  ) async {
    final transport = SharingTransport();
    await start(tester, transport);
    await tester.tap(find.text('Project access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invite client'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'new@example.test');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();
    // The updated entry renders in both the directory and the access sheet.
    expect(find.text('new@example.test'), findsNWidgets(2));
    expect(find.textContaining('Invite pending'), findsOneWidget);
    expect(
      transport.writes.single.$1,
      '/share/update-access/project/project-1/',
    );
  });

  testWidgets(
    'message from a linked client opens its live conversation directly',
    (tester) async {
      final transport = SharingTransport();
      final container = await start(tester, transport);
      await tester.tap(find.text('Studio contact'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Message'));
      await tester.pumpAndSettle();
      expect(find.text('Ada Client'), findsOneWidget);
      expect(transport.writes.single.$1, '/chat/start-dm/solo/');
      expect(
        transport.reads
            .map((request) => request.$1)
            .where((path) => path.startsWith('/chat/')),
        ['/chat/list-messages/dm-1/'],
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      container.dispose();
    },
  );

  testWidgets('Collaborators lists people and invites a team member', (
    tester,
  ) async {
    final transport = SharingTransport();
    await start(tester, transport, path: '/collaborators');
    Future<void> reveal(Finder target) => tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ada Client'), findsOneWidget);
    await reveal(find.text('member@example.test'));
    // The client's card can show what they see.
    await reveal(find.text('What they see'));
    await tester.tap(find.text('What they see'));
    await tester.pumpAndSettle();
    expect(find.text('Work progress'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invite people'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Team member'));
    await tester.pumpAndSettle();
    expect(find.text('Invite a team member'), findsOneWidget);
    final emails = find.descendant(
      of: find.byType(InviteEmailField),
      matching: find.byType(TextField),
    );
    await tester.enterText(emails, 'new@example.test ');
    await tester.pumpAndSettle();
    final send = find.text('Send invite');
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(transport.writes.single.$2, {
      'action': 'invite',
      'emails': ['new@example.test'],
      'role': 'member',
      'level': 'edit',
    });
    expect(find.text('Invite sent'), findsOneWidget);
    await reveal(find.text('new@example.test'));
    expect(find.text("Hasn't joined yet"), findsOneWidget);
  });
}
