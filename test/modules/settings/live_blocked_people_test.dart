import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/modules/chat/data/chat_repository.dart';
import 'package:sabi_pipu_tms/modules/chat/domain/chat_content.dart';
import 'package:sabi_pipu_tms/modules/settings/presentation/blocked_people_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

/// The server's block list, answered at once.
class _Blocks implements ChatManageRepository {
  final people = [const ChatMember('tunde', 'Tunde Bakare', 'Sales lead')];
  final calls = <String>[];

  @override
  Future<List<ChatMember>> blocked() async => [...people];

  @override
  Future<void> unblock(String userId) async {
    calls.add('unblock $userId');
    people.removeWhere((p) => p.id == userId);
  }

  @override
  Future<void> block(String userId) async => calls.add('block $userId');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  testWidgets('live blocked people come from the server and unblock', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final blocks = _Blocks();
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        chatManageRepositoryProvider.overrideWithValue(blocks),
      ],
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
              home: const BlockedPeopleScreen(),
            ),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await settle();

    expect(find.text('Tunde Bakare'), findsOneWidget);
    expect(find.text('Sales lead'), findsOneWidget);
    await tester.tap(find.text('Unblock'));
    await settle();
    expect(blocks.calls, ['unblock tunde']);
    expect(find.text('Tunde Bakare is unblocked'), findsOneWidget);
    expect(find.text('Tunde Bakare'), findsNothing);
  });
}
