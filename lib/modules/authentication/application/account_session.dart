import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../onboarding/data/onboarding_progress.dart';
import '../data/auth_repository.dart';
import '../domain/account.dart';

final accountSessionProvider = NotifierProvider<AccountSession, Account?>(
  AccountSession.new,
);

final accountWorkspacesProvider =
    FutureProvider.autoDispose<List<AccountWorkspace>>((ref) async {
      final accountId = ref.watch(
        accountSessionProvider.select((account) => account?.id),
      );
      if (accountId == null) return [];
      final repository =
          ref.watch(authRepositoryProvider) as LiveAuthRepository;
      final workspaces = await guardSession(ref, repository.workspaces);
      if (ref.mounted &&
          workspaces.any((workspace) => workspace.approval == 'pending')) {
        final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
        ref.onDispose(timer.cancel);
      }
      return workspaces;
    });

class AccountSession extends Notifier<Account?> {
  int _revision = 0;
  int get revision => _revision;

  @override
  Account? build() => null;

  Future<Account?> restore() async {
    final revision = _revision;
    final account = await ref.read(authRepositoryProvider).restore();
    if (revision != _revision) {
      throw const AccountFailure(NetworkFailureType.cancelled);
    }
    if (account?.id != state?.id) _revision++;
    state = account;
    return account;
  }

  Future<bool> shouldResumeOnboarding(Account account) async {
    final progress = await OnboardingProgress(account.id).load();
    return progress != null && progress != 'complete';
  }

  /// The last sign-out was the user's choice rather than an expired
  /// session, so screens shouldn't send them to Sign in.
  bool get signedOutByUser => _byUser;
  bool _byUser = false;

  void update(Account account, {bool newSession = false}) {
    if (newSession || state?.id != account.id) _revision++;
    _byUser = false;
    state = account;
  }

  Future<void> signOut({bool byUser = false}) async {
    _byUser = byUser;
    final revision = ++_revision;
    try {
      await ref.read(authRepositoryProvider).signOut();
    } finally {
      if (ref.mounted && revision == _revision) state = null;
    }
  }

  Future<bool> expire(AccountFailure error, {int? revision}) async {
    if (error.type != NetworkFailureType.unauthorized) return false;
    if (revision != null && revision != _revision) return false;
    if (state == null) return true;
    await signOut();
    return true;
  }
}

/// Runs a request for the signed-in user and signs out when the server says
/// the session has expired.
Future<T> guardSession<T>(Ref ref, Future<T> Function() operation) async {
  final session = ref.read(accountSessionProvider.notifier);
  final revision = session.revision;
  final signedIn = ref.read(accountSessionProvider) != null;
  try {
    final result = await operation();
    if (signedIn && session.revision != revision) {
      throw const AccountFailure(NetworkFailureType.cancelled);
    }
    return result;
  } on AccountFailure catch (error) {
    if (ref.mounted && signedIn) {
      await session.expire(error, revision: revision);
    }
    rethrow;
  }
}
