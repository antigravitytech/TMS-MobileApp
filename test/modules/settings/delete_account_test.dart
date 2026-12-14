import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/authentication/presentation/welcome_screen.dart';
import 'package:sabi_pipu_tms/modules/settings/application/delete_account_controller.dart';
import 'package:sabi_pipu_tms/modules/settings/data/account_deletion_repository.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

class _Instant implements AccountDeletionRepository {
  final reasons = <String>[];
  AccountFailure? refuse;

  @override
  Future<void> deleteAccount({String reason = ''}) async {
    if (refuse case final failure?) throw failure;
    reasons.add(reason);
  }
}

/// Answers `DELETE /auth/delete-account/` with [status].
class _Transport implements NetworkCallsRepository {
  int status = 200;
  final deletes = <(String, Object?, bool)>[];

  @override
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
  }) async {
    deletes.add((path, data, withToken));
    if (status < 300) {
      return ApiResponse<T>.success(
        {'message': 'Account deleted successfully.'} as T,
      );
    }
    return ApiResponse<T>.error(
      'refused',
      statusCode: status,
      failureType: NetworkFailureType.fromStatusCode(status),
      response: Response(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: {'detail': 'Not authenticated'},
      ),
    );
  }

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

  ProviderContainer withRepository(AccountDeletionRepository repo) {
    final container = ProviderContainer.test(
      overrides: [accountDeletionRepositoryProvider.overrideWithValue(repo)],
    );
    container.listen(deleteAccountProvider, (_, _) {});
    return container;
  }

  test('deleting needs a reason, consent and, for Other, details', () async {
    final repo = _Instant();
    final container = withRepository(repo);
    final notifier = container.read(deleteAccountProvider.notifier);

    expect(await notifier.submit(), isFalse);
    notifier
      ..choose(DeletionReason.other)
      ..understand(true);
    expect(container.read(deleteAccountProvider).canSubmit, isFalse);
    notifier.describe('  Moving teams  ');

    expect(await notifier.submit(), isTrue);
    expect(repo.reasons, ['other: Moving teams']);
    expect(container.read(deleteAccountProvider).deleted, isTrue);

    // Once deleted, the form is locked and can't be sent again.
    notifier.choose(DeletionReason.privacy);
    expect(await notifier.submit(), isFalse);
    expect(container.read(deleteAccountProvider).reason, DeletionReason.other);
    expect(repo.reasons, hasLength(1));
  });

  test('a failed deletion keeps the form and says why', () async {
    final repo = _Instant()
      ..refuse = const AccountFailure(NetworkFailureType.connection);
    final container = withRepository(repo);
    final notifier = container.read(deleteAccountProvider.notifier)
      ..choose(DeletionReason.anotherApp)
      ..understand(true);

    expect(await notifier.submit(), isFalse);
    final state = container.read(deleteAccountProvider);
    expect(state.failure, NetworkFailureType.connection);
    expect(state.canSubmit, isTrue);

    repo.refuse = null;
    expect(await notifier.submit(), isTrue);
    expect(repo.reasons, ['another_app']);
  });

  test('the live call sends DELETE with the reason, or no body', () async {
    final transport = _Transport();
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    final repo = container.read(accountDeletionRepositoryProvider);

    await repo.deleteAccount(reason: ' privacy: Too much tracking ');
    await repo.deleteAccount(reason: '   ');
    expect(transport.deletes.map((d) => d.$1), [
      '/auth/delete-account/',
      '/auth/delete-account/',
    ]);
    expect(transport.deletes.map((d) => d.$2), [
      {'reason': 'privacy: Too much tracking'},
      null,
    ]);
    expect(transport.deletes.every((d) => d.$3), isTrue);

    transport.status = 401;
    await expectLater(
      repo.deleteAccount(reason: 'privacy'),
      throwsA(
        isA<AccountFailure>().having(
          (f) => f.type,
          'type',
          NetworkFailureType.unauthorized,
        ),
      ),
    );
  });

  testWidgets('deleting the account signs out to Welcome', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _Instant();
    final container = ProviderContainer.test(
      overrides: [accountDeletionRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.deleteAccount.name),
    ]).ignore();
    await settle();

    await tester.tap(find.text('I’m using another app'));
    await tester.enterText(find.byType(TextField), 'Team moved');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Delete my account'));
    await settle();
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.text('Delete account').last);
    await settle();

    expect(repo.reasons, ['another_app: Team moved']);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Your account has been deleted'), findsOneWidget);
  });
}
