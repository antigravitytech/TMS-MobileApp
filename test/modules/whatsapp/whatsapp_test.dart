import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/constants/constants.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/whatsapp/application/whatsapp_controller.dart';
import 'package:sabi_pipu_tms/modules/whatsapp/data/whatsapp_repository.dart';
import 'package:sabi_pipu_tms/modules/whatsapp/domain/whatsapp_link.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

const _link = {
  'id': 'wa-1',
  'phone': '+2348012345678',
  'status': 'active',
  'notifications_enabled': true,
  'linked_at': '2026-12-07T08:05:00Z',
  'expires_at': null,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });
  setUp(MockWhatsAppRepository.reset);

  test('phone helpers match what the backend accepts', () {
    expect(normalizeWhatsAppPhone('+234 801-234 (5678)'), '+2348012345678');
    expect(normalizeWhatsAppPhone('08012345678'), isNull);
    expect(normalizeWhatsAppPhone('+1234'), isNull);
    expect(suggestedWhatsAppPhone('0803 157 4271'), '+2348031574271');
    expect(suggestedWhatsAppPhone(null), '+234');
    expect(prettyWhatsAppPhone('+2348031574271'), '+234 803 157 4271');
    expect(
      whatsAppBotChat().toString(),
      'https://wa.me/${AppConstants.whatsappBotNumber}?text=LINK',
    );
  });

  group('live repository', () {
    late _Transport transport;
    late LiveWhatsAppRepository repo;
    setUp(() {
      transport = _Transport();
      repo = LiveWhatsAppRepository(transport);
    });

    test('get-link: null is no link, an object is the link', () async {
      transport.replies['/whatsapp/get-link/'] = (200, null);
      expect(await repo.link(), isNull);
      transport.replies['/whatsapp/get-link/'] = (200, _link);
      final link = await repo.link();
      expect((link?.phone, link?.alerts), ('+2348012345678', true));
    });

    test('requests, verifies, toggles alerts and unlinks', () async {
      transport.replies['/whatsapp/request-link/'] = (
        200,
        {
          'message': 'Send LINK…',
          'phone': '+2348012345678',
          'expires_at': '2026-12-07T09:15:00Z',
        },
      );
      transport.replies['/whatsapp/verify-link/'] = (200, _link);
      transport.replies['/whatsapp/update-preferences/'] = (
        200,
        {..._link, 'notifications_enabled': false},
      );
      transport.replies['/whatsapp/unlink/'] = (200, {'message': 'Unlinked.'});

      final hold = await repo.request('+2348012345678');
      expect(hold.phone, '+2348012345678');
      expect((await repo.verify('123456')).id, 'wa-1');
      expect((await repo.setAlerts(false)).alerts, isFalse);
      await repo.unlink();
      expect(transport.writes, [
        [
          'POST',
          '/whatsapp/request-link/',
          {'phone': '+2348012345678'},
        ],
        [
          'POST',
          '/whatsapp/verify-link/',
          {'code': '123456'},
        ],
        [
          'PUT',
          '/whatsapp/update-preferences/',
          {'notifications_enabled': false},
        ],
        ['DELETE', '/whatsapp/unlink/', null],
      ]);
    });

    test('refusals become typed failures', () async {
      for (final (status, reason) in [
        (400, WhatsAppLinkError.wrongCode),
        (404, WhatsAppLinkError.noCode),
        (409, WhatsAppLinkError.taken),
        (422, WhatsAppLinkError.invalidPhone),
        (429, WhatsAppLinkError.tooMany),
      ]) {
        transport.replies['/whatsapp/verify-link/'] = (status, null);
        await expectLater(
          repo.verify('000000'),
          throwsA(
            isA<WhatsAppFailure>().having((f) => f.reason, 'reason', reason),
          ),
        );
      }
    });
  });

  group('linking steps', () {
    test('check the number and code, then link', () async {
      final c = ProviderContainer.test();
      final sub = c.listen(whatsAppLinkProvider, (_, _) {});
      addTearDown(sub.close);
      expect(await c.read(whatsAppLinkProvider.future), isNull);
      final steps = c.listen(whatsAppFlowProvider, (_, _) {});
      addTearDown(steps.close);
      final flow = c.read(whatsAppFlowProvider.notifier);

      expect(await flow.submitNumber('0801 234 5678'), isNull);
      expect(
        c.read(whatsAppFlowProvider).phoneIssue,
        WhatsAppIssue.invalidPhone,
      );

      final hold = await flow.submitNumber('+234 801 234 5678');
      expect(hold?.phone, '+2348012345678');
      expect(c.read(whatsAppFlowProvider).step, WhatsAppStep.send);

      flow.toCode();
      expect(await flow.submitCode('12'), isFalse);
      expect(c.read(whatsAppFlowProvider).codeIssue, WhatsAppIssue.codeFormat);
      expect(await flow.submitCode('654321'), isFalse);
      expect(c.read(whatsAppFlowProvider).codeIssue, WhatsAppIssue.wrongCode);

      expect(await flow.submitCode(MockWhatsAppRepository.demoCode), isTrue);
      expect(c.read(whatsAppLinkProvider).value?.phone, '+2348012345678');
      expect(c.read(whatsAppFlowProvider).step, WhatsAppStep.number);
    });

    test(
      'an account linked elsewhere shows as linked, not as an error',
      () async {
        final transport = _Transport()
          ..replies['/whatsapp/get-link/'] = (200, null)
          ..replies['/whatsapp/request-link/'] = (409, null);
        final c = ProviderContainer.test(
          overrides: [
            environmentProvider.overrideWithValue(
              const AppEnvironment(source: DataSource.live),
            ),
            networkCallsRepositoryProvider.overrideWithValue(transport),
          ],
        );
        final sub = c.listen(whatsAppLinkProvider, (_, _) {});
        addTearDown(sub.close);
        await c.read(whatsAppLinkProvider.future);
        transport.replies['/whatsapp/get-link/'] = (200, _link);
        final steps = c.listen(whatsAppFlowProvider, (_, _) {});
        addTearDown(steps.close);
        final flow = c.read(whatsAppFlowProvider.notifier);
        expect(await flow.submitNumber('+2348012345678'), isNull);
        expect(c.read(whatsAppFlowProvider).phoneIssue, isNull);
        expect(c.read(whatsAppLinkProvider).value?.id, 'wa-1');
      },
    );
  });

  testWidgets('link a number on the WhatsApp page', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    Future<void> go(TmsRoute route) async {
      container.read(routerConfigProvider).replaceAll([
        NamedRoute(route.name),
      ]).ignore();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    await go(TmsRoute.notificationSettings);
    expect(find.text('WhatsApp'), findsNothing);

    await go(TmsRoute.whatsappSettings);
    expect(find.text('Your work, on WhatsApp'), findsOneWidget);
    expect(find.text('What you can send'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '+234 801 234 5678');
    await tester.tap(find.text('Continue'));
    await settle();
    expect(find.text('Open WhatsApp'), findsOneWidget);
    expect(find.text('+234 801 234 5678'), findsOneWidget);

    await tester.tap(find.text('I have the code'));
    await settle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Link number'));
    await settle();
    expect(find.text('Linked to +234 801 234 5678'), findsOneWidget);
    expect(find.text('WhatsApp alerts'), findsOneWidget);

    await go(TmsRoute.notificationSettings);
    expect(find.text('WhatsApp'), findsWidgets);
  });
}

/// Answers each path with its (status, body) in [replies].
class _Transport implements NetworkCallsRepository {
  final replies = <String, (int, Object?)>{};
  final writes = <List<Object?>>[];

  ApiResponse<T> _reply<T>(String path) {
    final (status, body) = replies[path] ?? fail('Unexpected call to $path');
    if (status < 300) return ApiResponse<T>.success(body as T?);
    return ApiResponse<T>.error(
      'refused',
      statusCode: status,
      failureType: NetworkFailureType.fromStatusCode(status),
      response: Response(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: {'detail': 'refused'},
      ),
    );
  }

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async => _reply(path);

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    writes.add(['POST', path, data]);
    return _reply(path);
  }

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async {
    writes.add(['PUT', path, data]);
    return _reply(path);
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
    writes.add(['DELETE', path, data]);
    return _reply(path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
