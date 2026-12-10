import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/services/speech_recognition_service.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  testWidgets('Home microphone listens and searches the recognized words', (
    tester,
  ) async {
    final speech = _FixtureSpeech();
    final container = ProviderContainer.test(
      overrides: [speechRecognitionServiceProvider.overrideWithValue(speech)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
    await tester.pumpAndSettle();

    Future<void> openMic() async {
      await tester.tap(find.byTooltip('Voice search'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Listening…'), findsOneWidget);
    }

    await openMic();
    speech.emit(const SpeechVolume(.75));
    speech.emit(const SpeechTranscript('web'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('web'), findsOneWidget);
    expect(router.currentPath, TmsRoute.home.path);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(speech.cancellations, 1);
    expect(router.currentPath, TmsRoute.home.path);

    await openMic();
    speech.emit(const SpeechStatusChanged(SpeechStatus.done));
    await tester.pumpAndSettle();
    expect(
      find.text('I didn’t catch that. Try speaking again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pump();
    speech.emit(const SpeechTranscript('  webhook  '));
    speech.emit(const SpeechStatusChanged(SpeechStatus.finishing));
    await tester.pump();
    expect(find.text('Finishing your search…'), findsOneWidget);
    speech.emit(const SpeechStatusChanged(SpeechStatus.done));
    await tester.pumpAndSettle();

    expect(router.currentPath, TmsRoute.search.path);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'webhook',
    );
    expect(find.text('Payment webhook retry handler'), findsOneWidget);
  });
}

class _FixtureSpeech implements SpeechRecognitionService {
  void Function(SpeechEvent)? _onEvent;
  int cancellations = 0;

  void emit(SpeechEvent event) => _onEvent?.call(event);

  @override
  Future<void> listen(
    void Function(SpeechEvent) onEvent, {
    bool dictation = false,
  }) async {
    _onEvent = onEvent;
    emit(const SpeechStatusChanged(SpeechStatus.listening));
  }

  @override
  Future<void> stop() async =>
      emit(const SpeechStatusChanged(SpeechStatus.done));

  @override
  Future<void> cancel() async {
    cancellations++;
    _onEvent = null;
  }
}
