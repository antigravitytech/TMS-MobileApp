import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/services/share_target_service.dart';
import 'package:sabi_pipu_tms/modules/chat/presentation/widgets/chat_widgets.dart';
import 'package:sabi_pipu_tms/modules/share/application/incoming_share.dart';
import 'package:sabi_pipu_tms/modules/share/presentation/share_target_screen.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';
import '../../support/fake_share_target.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  Future<(ProviderContainer, FakeShareTarget)> open(
    WidgetTester tester,
    SharePayload share,
  ) async {
    final platform = FakeShareTarget(pending: [share]);
    final container = ProviderContainer(
      overrides: [shareTargetServiceProvider.overrideWithValue(platform)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    // The share waits on the opening screens.
    expect(container.read(incomingShareProvider)?.id, share.id);
    expect(find.byType(ShareTargetScreen), findsNothing);
    await container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.home.name),
    ]);
    await tester.pumpAndSettle();
    return (container, platform);
  }

  testWidgets('a share opens "Send to" and fills the chat picked', (
    tester,
  ) async {
    final (container, _) = await open(
      tester,
      const SharePayload(id: 's1', text: 'Agenda https://example.com/a'),
    );
    final router = container.read(routerConfigProvider);
    expect(router.current.name, TmsRoute.shareTarget.name);
    expect(find.text('Send to'), findsOneWidget);
    expect(find.text('Sharing text'), findsOneWidget);
    expect(find.text('Agenda https://example.com/a'), findsOneWidget);

    // The iOS extension's link only brings the app forward.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('pushRouteInformation', {
          'location': 'sabipipu://share',
          'state': null,
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(router.current.name, TmsRoute.shareTarget.name);

    final chat = find.byType(ChatListRow).first;
    final name = tester.widget<ChatListRow>(chat).row.name;
    await tester.tap(chat);
    await tester.pumpAndSettle();
    expect(router.current.name, TmsRoute.conversation.name);
    expect(find.text(name), findsWidgets);
    final composer = tester.widget<TextField>(find.byType(TextField).last);
    expect(composer.controller?.text, 'Agenda https://example.com/a');
    expect(container.read(incomingShareProvider), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving "Send to" drops the share and its files', (
    tester,
  ) async {
    final (container, platform) = await open(
      tester,
      const SharePayload(
        id: 's2',
        files: [
          SharedFile(
            path: '/cache/shared_content/s2/0/Brief.pdf',
            name: 'Brief.pdf',
            mimeType: 'application/pdf',
            size: 2048,
          ),
        ],
      ),
    );
    expect(find.text('Sharing 1 file'), findsOneWidget);
    expect(find.text('Brief.pdf'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(container.read(incomingShareProvider), isNull);
    expect(platform.discarded, ['/cache/shared_content/s2/0/Brief.pdf']);
    expect(
      container.read(routerConfigProvider).current.name,
      isNot(TmsRoute.shareTarget.name),
    );
    expect(tester.takeException(), isNull);
  });
}
