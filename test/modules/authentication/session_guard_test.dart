import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

const _account = Account(
  id: 'member',
  email: 'fixture@example.test',
  firstName: 'Ari',
  lastName: 'Lee',
  verified: true,
);

void main() {
  test(
    'a 401 from a previous login cannot sign out a renewed session for the same account',
    () async {
      final container = ProviderContainer.test();
      final session = container.read(accountSessionProvider.notifier);
      session.update(_account);
      final response = Completer<void>();
      final request = container.read(
        Provider((ref) => guardSession(ref, () => response.future)),
      );
      final check = expectLater(request, throwsA(isA<AccountFailure>()));
      session.update(_account, newSession: true);
      response.completeError(
        const AccountFailure(NetworkFailureType.unauthorized),
      );
      await check;
      expect(container.read(accountSessionProvider), _account);
    },
  );

  test('only an authentication failure expires the current session', () async {
    final container = ProviderContainer.test();
    final session = container.read(accountSessionProvider.notifier);
    session.update(_account);
    final provider = Provider(
      (ref) =>
          (NetworkFailureType type) =>
              guardSession<void>(ref, () async => throw AccountFailure(type)),
    );
    final request = container.read(provider);
    await expectLater(
      request(NetworkFailureType.forbidden),
      throwsA(isA<AccountFailure>()),
    );
    expect(container.read(accountSessionProvider), _account);
    await expectLater(
      request(NetworkFailureType.unauthorized),
      throwsA(isA<AccountFailure>()),
    );
    expect(container.read(accountSessionProvider), isNull);
  });

  test('parallel errors prioritize an expired session', () {
    expect(
      () => requireAuthorizedResponses([
        ApiResponse<Object?>.error(
          'fixture',
          failureType: NetworkFailureType.server,
        ),
        ApiResponse<Object?>.error('fixture', statusCode: 401),
      ]),
      throwsA(
        isA<AccountFailure>().having(
          (failure) => failure.type,
          'type',
          NetworkFailureType.unauthorized,
        ),
      ),
    );
  });
}
