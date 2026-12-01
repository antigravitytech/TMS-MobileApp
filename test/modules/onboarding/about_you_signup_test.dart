import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/onboarding/application/profile_setup_notifier.dart';
import 'package:sabi_pipu_tms/modules/onboarding/application/workspace_enrollment.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_setup.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records sign-up and verification calls instead of reaching the server.
class _Auth implements LiveAuthRepository {
  Map<String, Object?>? signedUp;
  final calls = <String>[];
  bool verified = false;
  bool rejectCode = false;

  Account get _account => Account(
    id: 'me',
    email: 'ada@acme.test',
    firstName: 'Ada',
    lastName: 'Obi',
    verified: verified,
  );

  /// The email was registered by an earlier, unfinished sign-up.
  String? registeredPassword;

  @override
  Future<Account> signup(Map<String, Object?> fields) async {
    signedUp = fields;
    if (registeredPassword != null) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    return _account;
  }

  @override
  Future<Account> signIn(
    String email,
    String password,
    bool remember,
    Duration delay,
  ) async {
    calls.add('sign in $email');
    if (password != registeredPassword) {
      throw const AccountFailure(NetworkFailureType.unauthorized);
    }
    return _account;
  }

  @override
  Future<void> verifyEmail({String? email, String? code, String? token}) async {
    calls.add('verify $email $code');
    if (rejectCode) throw const AccountFailure(NetworkFailureType.validation);
    verified = true;
  }

  @override
  Future<Account?> restore() async => _account;

  @override
  Future<void> resendVerification(String email) async =>
      calls.add('resend $email');

  @override
  Future<void> requestEmailChange(String email, String password) async =>
      calls.add('change $email');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Auth auth;
  late ProviderContainer c;

  ProviderContainer start(WorkspaceKind kind) {
    SharedPreferences.setMockInitialValues({});
    auth = _Auth();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        networkCallsRepositoryProvider.overrideWithValue(_NoRequests()),
      ],
    );
    c
        .read(pendingSignupProvider.notifier)
        .hold(WorkspaceSignup('Acme Group', kind, const WorkspaceSetup()));
    c.listen(profileSetupProvider, (_, _) {});
    return c;
  }

  ProfileSetupNotifier fill({String password = 'longenough'}) =>
      c.read(profileSetupProvider.notifier)
        ..setFirstName('Ada')
        ..setLastName('Obi')
        ..setEmail('ada@acme.test')
        ..setPhone('+234 803 555 0142')
        ..setPassword(password);

  ProfileSetupStep step() => c.read(profileSetupProvider).step;

  test('opening About you as a new user sends no request', () async {
    start(WorkspaceKind.business);
    expect(
      await c.read(profileSetupProvider.notifier).loadProfile(),
      ProfileSetupResult.stay,
    );
    expect(step(), ProfileSetupStep.profile);
  });

  test('About you creates the account, then Verify your email', () async {
    start(WorkspaceKind.business);
    expect(await fill().advance(), ProfileSetupResult.stay);
    expect(auth.signedUp?['workspace_name'], 'Acme Group');
    expect(auth.signedUp?['workspace_type'], 'business');
    expect(auth.signedUp?['email'], 'ada@acme.test');
    expect(auth.signedUp?['password'], 'longenough');
    expect(auth.signedUp?['phone'], '+234 803 555 0142');
    expect(step(), ProfileSetupStep.verify);
    expect(c.read(pendingSignupProvider), isNull);
  });

  test('the code verifies the email and moves on to Birthday', () async {
    start(WorkspaceKind.family);
    final about = fill();
    await about.advance();
    expect(auth.signedUp?['workspace_type'], 'family');
    about.setCode('12 34 56');
    expect(c.read(profileSetupProvider).code, '123456');
    expect(await about.advance(), ProfileSetupResult.stay);
    expect(auth.calls, ['verify ada@acme.test 123456']);
    expect(step(), ProfileSetupStep.birthday);
    // Back goes to About you, not to the code already entered.
    about.previousStep();
    expect(step(), ProfileSetupStep.profile);
  });

  test('a wrong code stays on the page with the reason', () async {
    start(WorkspaceKind.business);
    final about = fill();
    await about.advance();
    auth.rejectCode = true;
    about.setCode('000000');
    expect(await about.advance(), ProfileSetupResult.accountFailed);
    expect(about.failure?.type, NetworkFailureType.validation);
    expect(step(), ProfileSetupStep.verify);
  });

  test('resend and wrong email', () async {
    start(WorkspaceKind.business);
    final about = fill();
    await about.advance();
    expect(await about.resendCode(), isTrue);
    expect(auth.calls.last, 'resend ada@acme.test');
    about.wrongEmail();
    expect(step(), ProfileSetupStep.profile);
    expect(c.read(profileSetupProvider).changingEmail, isTrue);
    about.setEmail('ada@acme.ng');
    expect(await about.advance(), ProfileSetupResult.stay);
    expect(auth.calls.last, 'change ada@acme.ng');
    expect(step(), ProfileSetupStep.verify);
    expect(about.verifyEmail, 'ada@acme.ng');
  });

  test('only a new Business is named on About you', () {
    start(WorkspaceKind.business);
    expect(c.read(profileSetupProvider).askWorkspace, isTrue);
    start(WorkspaceKind.family);
    expect(c.read(profileSetupProvider).askWorkspace, isFalse);
  });

  test(
    'an unfinished sign-up for the email resumes with its password',
    () async {
      start(WorkspaceKind.family);
      auth.registeredPassword = 'longenough';
      expect(await fill().advance(), ProfileSetupResult.stay);
      expect(auth.calls, ['sign in ada@acme.test']);
      expect(step(), ProfileSetupStep.verify);
      expect(c.read(pendingSignupProvider), isNull);
    },
  );

  test('a resumed sign-up that is already verified skips the code', () async {
    start(WorkspaceKind.family);
    auth
      ..registeredPassword = 'longenough'
      ..verified = true;
    await fill().advance();
    expect(step(), ProfileSetupStep.birthday);
  });

  test('an email someone else registered says so and stays', () async {
    start(WorkspaceKind.business);
    auth.registeredPassword = 'someone-elses';
    final about = fill();
    expect(await about.advance(), ProfileSetupResult.accountFailed);
    expect(about.failure?.code, AccountFailure.emailRegistered);
    expect(step(), ProfileSetupStep.profile);
    expect(c.read(pendingSignupProvider), isNotNull);
  });

  test('a short password or bad email sends nothing', () async {
    start(WorkspaceKind.business);
    final about = fill(password: 'short');
    expect(c.read(profileSetupProvider).canContinue, isFalse);
    expect(await about.advance(), ProfileSetupResult.stay);
    about
      ..setPassword('longenough')
      ..setEmail('not-an-email');
    expect(await about.advance(), ProfileSetupResult.stay);
    expect(auth.signedUp, isNull);
  });
}

/// Fails the test if any request is made.
class _NoRequests implements NetworkCallsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No request expected: ${invocation.memberName}');
}
