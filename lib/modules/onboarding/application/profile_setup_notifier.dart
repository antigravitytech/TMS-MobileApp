import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/application/account_actions.dart';
import '../data/profile_setup_repository.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'workspace_enrollment.dart';
import '../../workspace/application/workspace_preview.dart';
import 'profile_setup_state.dart';

export 'profile_setup_state.dart';
import '../data/onboarding_progress.dart';

final profileSetupProvider =
    NotifierProvider.autoDispose<ProfileSetupNotifier, ProfileSetupState>(
      ProfileSetupNotifier.new,
    );

class ProfileSetupNotifier extends Notifier<ProfileSetupState> {
  bool _pickingPhoto = false;

  @override
  ProfileSetupState build() {
    if (!ref.read(environmentProvider).isLive) {
      // The preview shows the account fields as the design does.
      return ProfileSetupState(
        birthday: DateTime(1997, 11, 23),
        email: 'chioma@acmegroup.com',
        showAccount: true,
        askWorkspace: true,
        workspace: 'Acme Group',
      );
    }
    final account = ref.read(accountSessionProvider);
    final pending = account == null ? ref.read(pendingSignupProvider) : null;
    final today = DateTime.now();
    return ProfileSetupState(
      withAccount: pending != null,
      showAccount: pending != null,
      // A new Business is named here; other types name theirs in Setup.
      askWorkspace: pending?.kind == WorkspaceKind.business,
      workspace: pending?.name ?? '',
      first: account?.firstName ?? '',
      last: account?.lastName ?? '',
      job: account?.jobTitle ?? '',
      photoUrl: account?.photo,
      birthday:
          account?.birthday ?? DateTime(today.year, today.month, today.day),
      birthdayVisible: account?.birthdayVisible ?? true,
      roles: const {},
      verified: account?.verified ?? false,
    );
  }

  Future<ProfileSetupResult> loadProfile() async {
    final repository = ref.read(profileSetupRepositoryProvider);
    if (repository is! LiveProfileSetupRepository) {
      return ProfileSetupResult.stay;
    }
    // A new user has no account yet: "About you" creates it, so there's no
    // profile to load (the request would fail and look like a lost session).
    if (state.withAccount || ref.read(accountSessionProvider) == null) {
      return ProfileSetupResult.stay;
    }
    final session = ref.read(accountSessionProvider.notifier);
    final revision = session.revision;
    state = state.copyWith(saving: true);
    try {
      final account = await repository.getProfile();
      if (session.revision != revision) return ProfileSetupResult.stay;
      session.update(account);
      // An unfinished setup starts again from About you after a restart,
      // prefilled with what was saved, so every later page has a way back.
      await OnboardingProgress(account.id).save(ProfileSetupStep.profile.name);
      if (ref.mounted) state = build();
      return ProfileSetupResult.stay;
    } on AccountFailure catch (error) {
      return await session.expire(error, revision: revision)
          ? ProfileSetupResult.expired
          : ProfileSetupResult.saveFailed;
    } catch (_) {
      return ProfileSetupResult.saveFailed;
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
  }

  void setFirstName(String value) => state = state.copyWith(first: value);
  void setLastName(String value) => state = state.copyWith(last: value);
  void setJobTitle(String value) => state = state.copyWith(job: value);
  void setEmail(String value) => state = state.copyWith(email: value);
  void setWorkspace(String value) => state = state.copyWith(workspace: value);
  void setPhone(String value) => state = state.copyWith(phone: value);
  void setPassword(String value) => state = state.copyWith(password: value);

  /// Why creating the account failed, for the screen's message.
  AccountFailure? failure;

  void selectColor(int index) =>
      state = state.copyWith(color: index, clearPhoto: true);

  void toggleRole(String role) {
    final roles = {...state.roles};
    if (!roles.add(role)) roles.remove(role);
    state = state.copyWith(roles: Set.unmodifiable(roles));
  }

  void setBirthday({int? year, int? month, int? day}) {
    final current = state.birthday;
    final selectedYear = year ?? current.year;
    final selectedMonth = month ?? current.month;
    final selectedDay = (day ?? current.day).clamp(
      1,
      _daysInMonth(selectedYear, selectedMonth),
    );
    state = state.copyWith(
      birthday: DateTime(selectedYear, selectedMonth, selectedDay),
    );
  }

  void setBirthdayVisibility(bool visible) =>
      state = state.copyWith(birthdayVisible: visible);

  void setCode(String value) =>
      state = state.copyWith(code: value.replaceAll(RegExp(r'\D'), ''));

  /// "Wrong email?": back to About you to correct it. Continuing there
  /// changes the new account's email.
  void wrongEmail() => state = state.copyWith(
    step: ProfileSetupStep.profile,
    changingEmail: true,
    code: '',
  );

  /// Sends the verification code again. Returns false when it failed.
  Future<bool> resendCode() async {
    if (!ref.read(environmentProvider).isLive) return true;
    try {
      await ref.read(accountActionsProvider).submit(AccountAction.resend, {
        'email': _verifyEmail,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The address the code went to: the account's, or the one typed.
  String get _verifyEmail =>
      ref.read(accountSessionProvider)?.email ?? state.email.trim();

  /// The address shown on "Verify your email".
  String get verifyEmail => state.changingEmail
      ? state.email.trim()
      : ref.read(accountSessionProvider)?.email ?? state.email.trim();

  /// Back goes to About you from either later page; there's no going back
  /// to a code that's already been entered.
  void previousStep() {
    if (state.saving || state.step == ProfileSetupStep.profile) return;
    state = state.copyWith(step: ProfileSetupStep.profile);
  }

  Future<ProfileSetupResult> choosePhoto() async {
    if (_pickingPhoto) return ProfileSetupResult.stay;
    _pickingPhoto = true;
    try {
      final bytes = await MediaService.pickImageBytes();
      if (ref.mounted && bytes != null) state = state.copyWith(photo: bytes);
      return ProfileSetupResult.stay;
    } catch (_) {
      return ProfileSetupResult.photoFailed;
    } finally {
      _pickingPhoto = false;
    }
  }

  Future<ProfileSetupResult> advance({bool skip = false}) async {
    final draft = state;
    // About you is required; only later pages can be skipped.
    if (skip && draft.step == ProfileSetupStep.profile) {
      return ProfileSetupResult.stay;
    }
    if (draft.saving || (!skip && !draft.canContinue)) {
      return ProfileSetupResult.stay;
    }

    final repository = ref.read(profileSetupRepositoryProvider);
    final session = ref.read(accountSessionProvider.notifier);
    final revision = session.revision;
    final live = repository is LiveProfileSetupRepository;
    final accountId = live ? ref.read(accountSessionProvider)?.id : null;
    final progress = accountId == null ? null : OnboardingProgress(accountId);
    state = state.copyWith(saving: true);
    try {
      switch (draft.step) {
        case ProfileSetupStep.profile:
          if (live && draft.withAccount) return await _createAccount(draft);
          if (live && draft.changingEmail) return await _changeEmail(draft);
          if (!skip) {
            final account = await repository.saveProfile(
              draft.first,
              draft.last,
              draft.job,
              draft.photo,
              phone: draft.phone.trim().isEmpty ? null : draft.phone,
            );
            if (session.revision != revision) return ProfileSetupResult.stay;
            if (account != null) session.update(account);
          }
          if (!live && draft.askWorkspace) {
            ref
                .read(workspacePreviewProvider)
                .setWorkspace(draft.workspace.trim());
          }
        case ProfileSetupStep.verify:
          if (live) {
            failure = null;
            try {
              await ref.read(accountActionsProvider).submit(
                AccountAction.verify,
                {'email': _verifyEmail, 'code': draft.code.trim()},
              );
            } on AccountFailure catch (error) {
              if (error.type == NetworkFailureType.unauthorized) rethrow;
              failure = error;
              return ProfileSetupResult.accountFailed;
            }
          }
        case ProfileSetupStep.birthday:
          if (!skip || !live) {
            await repository.saveBirthday(
              skip ? null : draft.birthday,
              draft.birthdayVisible,
            );
          }
          await progress?.save('complete');
          return ProfileSetupResult.complete;
      }
      // A confirmed email isn't verified again.
      final verified = draft.verified || draft.step == ProfileSetupStep.verify;
      final next = draft.step == ProfileSetupStep.profile && !verified
          ? ProfileSetupStep.verify
          : ProfileSetupStep.birthday;
      if (!ref.mounted) return ProfileSetupResult.stay;
      await progress?.save(next.name);
      if (ref.mounted) {
        state = state.copyWith(
          step: next,
          changingEmail: false,
          verified: verified,
        );
      }
      return ProfileSetupResult.stay;
    } on AccountFailure catch (error) {
      return await session.expire(error, revision: revision)
          ? ProfileSetupResult.expired
          : ProfileSetupResult.saveFailed;
    } catch (_) {
      return ProfileSetupResult.saveFailed;
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
  }

  /// Creates the account with the workspace chosen in Setup, uploads the
  /// chosen photo, then moves on to Birthday as before.
  Future<ProfileSetupResult> _createAccount(ProfileSetupState draft) async {
    final pending = ref.read(pendingSignupProvider);
    if (pending == null) return ProfileSetupResult.saveFailed;
    failure = null;
    try {
      await ref.read(accountActionsProvider).submit(
        AccountAction.register,
        {
          'first_name': draft.first,
          'last_name': draft.last,
          'email': draft.email,
          'password': draft.password,
          'phone': draft.phone,
        },
        signup: draft.askWorkspace
            ? WorkspaceSignup(
                draft.workspace.trim(),
                pending.kind,
                pending.setup,
              ).fields
            : pending.fields,
      );
    } on AccountFailure catch (error) {
      failure = error;
      return ProfileSetupResult.accountFailed;
    }
    ref.read(pendingSignupProvider.notifier).clear();
    if (draft.photo != null || draft.job.trim().isNotEmpty) {
      final account = await ref
          .read(profileSetupRepositoryProvider)
          .saveProfile(
            draft.first,
            draft.last,
            draft.job,
            draft.photo,
            phone: draft.phone.trim().isEmpty ? null : draft.phone,
          );
      if (account != null) {
        ref.read(accountSessionProvider.notifier).update(account);
      }
    }
    // A resumed sign-up may have confirmed its email already.
    final account = ref.read(accountSessionProvider);
    final next = account?.verified == true
        ? ProfileSetupStep.birthday
        : ProfileSetupStep.verify;
    if (account != null) await OnboardingProgress(account.id).save(next.name);
    if (ref.mounted) {
      state = state.copyWith(
        step: next,
        withAccount: false,
        askWorkspace: false,
        verified: next == ProfileSetupStep.birthday,
      );
    }
    return ProfileSetupResult.stay;
  }

  /// "Wrong email?" then Continue: asks to move the new account to the
  /// corrected address (the server sends it a confirmation), then back to
  /// "Verify your email".
  Future<ProfileSetupResult> _changeEmail(ProfileSetupState draft) async {
    final current = ref.read(accountSessionProvider)?.email;
    if (current != null && current == draft.email.trim()) {
      state = state.copyWith(
        step: ProfileSetupStep.verify,
        changingEmail: false,
      );
      return ProfileSetupResult.stay;
    }
    failure = null;
    try {
      await ref.read(accountActionsProvider).submit(
        AccountAction.requestEmailChange,
        {'email': draft.email.trim(), 'password': draft.password},
      );
    } on AccountFailure catch (error) {
      failure = error;
      return ProfileSetupResult.accountFailed;
    }
    if (ref.mounted) state = state.copyWith(step: ProfileSetupStep.verify);
    return ProfileSetupResult.stay;
  }
}

int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
