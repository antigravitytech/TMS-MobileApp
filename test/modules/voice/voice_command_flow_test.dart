import 'dart:convert';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/services/speech_recognition_service.dart';
import 'package:sabi_pipu_tms/modules/voice/data/voice_repository.dart';
import 'package:sabi_pipu_tms/modules/voice/domain/voice_catalog.dart';
import 'package:sabi_pipu_tms/modules/voice/domain/voice_command.dart';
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
  // The bundled catalog, read from disk so it loads inside the test clock.
  final voiceCatalog = VoiceCatalog.fromJson(
    jsonDecode(File(voiceCatalogAsset).readAsStringSync())
        as Map<String, dynamic>,
  );

  late ProviderContainer container;
  late _FixtureSpeech speech;
  late AppRouter router;

  /// Opens Home; [answer] stands in for the backend's reply.
  Future<void> openHome(
    WidgetTester tester, {
    Map<String, dynamic>? answer,
  }) async {
    speech = _FixtureSpeech();
    container = ProviderContainer.test(
      overrides: [
        speechRecognitionServiceProvider.overrideWithValue(speech),
        voiceCatalogProvider.overrideWith((_) async => voiceCatalog),
        if (answer != null)
          voiceRepositoryProvider.overrideWithValue(
            _Answer(VoiceCommand.fromJson({'matched': true, ...answer})),
          ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
    await tester.pumpAndSettle();
  }

  Future<void> openMic(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Voice command'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Listening…'), findsOneWidget);
  }

  /// Speaks [words]. Pass `settle: false` to check a message before its
  /// four seconds are up.
  Future<void> say(
    WidgetTester tester,
    String words, {
    bool settle = true,
  }) async {
    speech.emit(SpeechTranscript(words));
    speech.emit(const SpeechStatusChanged(SpeechStatus.done));
    if (settle) {
      await tester.pumpAndSettle();
      return;
    }
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Home microphone cancels, retries and runs a spoken search', (
    tester,
  ) async {
    await openHome(tester);

    await openMic(tester);
    speech.emit(const SpeechVolume(.75));
    speech.emit(const SpeechTranscript('web'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('web'), findsOneWidget);
    expect(router.currentPath, TmsRoute.home.path);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(speech.cancellations, 1);
    expect(router.currentPath, TmsRoute.home.path);

    await openMic(tester);
    speech.emit(const SpeechStatusChanged(SpeechStatus.done));
    await tester.pumpAndSettle();
    expect(
      find.text('I didn’t catch that. Try speaking again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await say(tester, '  search for webhook  ');

    expect(router.currentPath, TmsRoute.search.path);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'webhook',
    );
    expect(find.text('Payment webhook retry handler'), findsOneWidget);
  });

  testWidgets('Home microphone opens the page a command names', (tester) async {
    await openHome(tester);
    await openMic(tester);
    await say(tester, 'open my approvals');
    expect(router.currentPath, TmsRoute.approvals.path);
  });

  testWidgets('Nothing matched offers another try or a search', (tester) async {
    await openHome(tester);
    await openMic(tester);
    await say(tester, 'zebra quartz');
    expect(
      find.text(
        'I couldn\'t match that to anything in the app. Try saying it another way.',
      ),
      findsOneWidget,
    );
    expect(find.text('“zebra quartz”'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Listening…'), findsOneWidget);
    await say(tester, 'zebra quartz');

    await tester.tap(find.text('Search instead'));
    await tester.pumpAndSettle();
    expect(router.currentPath, TmsRoute.search.path);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'zebra quartz',
    );
  });

  testWidgets('A new task opens filled with what was said', (tester) async {
    await openHome(
      tester,
      answer: {
        'destination': 'new_task',
        'action': 'prefill',
        'params': {'title': 'Sales report', 'description': 'Q4 numbers'},
      },
    );
    await openMic(tester);
    await say(tester, 'new task sales report');
    expect(router.currentPath, TmsRoute.newTask.path);
    expect(find.widgetWithText(TextField, 'Sales report'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Q4 numbers'), findsOneWidget);
  });

  testWidgets('A task that isn\'t found opens the list and says so', (
    tester,
  ) async {
    await openHome(
      tester,
      answer: {
        'destination': 'task',
        'params': {'task': 'zebra quartz'},
      },
    );
    await openMic(tester);
    await say(tester, 'open the zebra quartz task', settle: false);
    expect(router.currentPath, TmsRoute.tasks.path);
    expect(
      find.text(
        'Couldn’t find “zebra quartz”, so here\'s the list.'.replaceAll(
          '’',
          "'",
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Clocking in asks first', (tester) async {
    await openHome(
      tester,
      answer: {'destination': 'attendance', 'action': 'clock_in'},
    );
    await openMic(tester);
    await say(tester, 'clock me in');
    expect(router.currentPath, TmsRoute.attendance.path);
    expect(find.text('Clock in now?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.text('Clock in now?'), findsNothing);
    expect(router.currentPath, TmsRoute.attendance.path);
  });
}

class _Answer implements VoiceRepository {
  _Answer(this.command);
  final VoiceCommand command;
  @override
  Future<VoiceCommand> resolve(VoiceRequest request) async => command;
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
