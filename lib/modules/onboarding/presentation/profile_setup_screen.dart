import '../../../shared/animation/slide_up_entrance.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../application/profile_setup_notifier.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import 'widgets/profile_avatar_picker.dart';
import 'widgets/birthday_setup.dart';
import 'widgets/profile_setup_form.dart';
import '../../authentication/presentation/widgets/account_action_form.dart'
    show accountErrorMessage;
import '../../authentication/application/account_session.dart';
import 'widgets/profile_setup_buttons.dart';
import 'widgets/verify_email_step.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  late bool _loading;

  @override
  void initState() {
    super.initState();
    // Only a signed-in user has a profile to load; a new user creates
    // their account on this page.
    _loading =
        ref.read(environmentProvider).isLive &&
        ref.read(accountSessionProvider) != null;
    if (_loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final notifier = ref.read(profileSetupProvider.notifier);
        await _handleResult(context, ref, notifier.loadProfile());
        if (mounted) setState(() => _loading = false);
      });
    }
  }

  Future<void> _handleResult(
    BuildContext context,
    WidgetRef ref,
    Future<ProfileSetupResult> action,
  ) async {
    final result = await action;
    if (!context.mounted) return;
    switch (result) {
      case ProfileSetupResult.stay:
        break;
      case ProfileSetupResult.expired:
        TmsRoute.signIn.reset(context);
      case ProfileSetupResult.accountFailed:
        final failure = ref.read(profileSetupProvider.notifier).failure;
        designToast(
          context,
          failure == null
              ? context.tr('network.errors.unknown')
              : accountErrorMessage(context, failure),
        );
      case ProfileSetupResult.complete:
        if (ref.read(environmentProvider).isLive) {
          // A new Business account sees "You're all set" first.
          (ref.read(profileSetupProvider.notifier).endsOnReady
                  ? TmsRoute.businessReady
                  : TmsRoute.home)
              .reset(context);
          return;
        }
        final directory = await ref
            .read(localWorkspacesProvider.future)
            .then<WorkspaceDirectory?>(
              (directory) => directory,
              onError: (Object _) => null,
            );
        if (!context.mounted) return;
        final destination = directory?.activeId == WorkspaceDirectory.companyId
            ? TmsRoute.businessReady
            : TmsRoute.home;
        destination.reset(context);
      case ProfileSetupResult.photoFailed:
        designToast(context, context.tr('onboarding.photo_pick_failed'));
      case ProfileSetupResult.saveFailed:
        designToast(
          context,
          context.tr('onboarding.profile_preferences_save_failed'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(profileSetupProvider);
    final notifier = ref.read(profileSetupProvider.notifier);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final step = setup.step;
    final isProfile = step == ProfileSetupStep.profile;
    // After a restart About you is the first screen; Back signs out and
    // starts sign-up from Welcome rather than leaving the app.
    final restarted = isProfile && !context.router.canPop();
    final canPop = isProfile && !setup.saving && !restarted;

    Future<void> leave() => signOutToWelcome(context, ref);

    void back() {
      if (setup.saving) return;
      if (restarted) {
        leave();
      } else if (canPop) {
        context.router.maybePop();
      } else {
        notifier.previousStep();
      }
    }

    void next({bool skip = false}) {
      FocusScope.of(context).unfocus();
      _handleResult(context, ref, notifier.advance(skip: skip));
    }

    final tr = context.tr;
    final caption = tr(switch (step) {
      ProfileSetupStep.profile => 'onboarding.about_you',
      ProfileSetupStep.birthday => 'common.birthday',
      ProfileSetupStep.verify => 'onboarding.verify.title',
    });
    final title = tr(switch (step) {
      ProfileSetupStep.profile => 'onboarding.let_your_team_know_who_you_are',
      ProfileSetupStep.birthday => 'onboarding.birthday_heading',
      ProfileSetupStep.verify => 'onboarding.verify.title',
    });
    final body = switch (step) {
      ProfileSetupStep.profile => ProfileSetupForm(
        first: setup.first,
        last: setup.last,
        email: setup.email,
        phone: setup.phone,
        password: setup.password,
        withAccount: setup.showAccount,
        color: setup.color,
        photo: setup.photo,
        photoUrl: setup.photoUrl,
        roles: setup.roles,
        onPhoto: () => _handleResult(context, ref, notifier.choosePhoto()),
        onColor: notifier.selectColor,
        onRole: notifier.toggleRole,
        onFirst: notifier.setFirstName,
        onLast: notifier.setLastName,
        onEmail: notifier.setEmail,
        onPhone: notifier.setPhone,
        onPassword: notifier.setPassword,
        workspace: setup.askWorkspace ? setup.workspace : null,
        workspaceSlug: setup.workspaceSlug,
        onWorkspace: notifier.setWorkspace,
      ),
      ProfileSetupStep.birthday => BirthdaySetup(
        date: setup.birthday,
        daysInMonth: setup.daysInBirthdayMonth,
        years: setup.birthdayYears,
        visible: setup.birthdayVisible,
        name: setup.first,
        onDay: (day) => notifier.setBirthday(day: day),
        onMonth: (month) => notifier.setBirthday(month: month),
        onYear: (year) => notifier.setBirthday(year: year),
        onVisible: notifier.setBirthdayVisibility,
      ),
      ProfileSetupStep.verify => VerifyEmailStep(
        email: notifier.verifyEmail,
        code: setup.code,
        busy: setup.saving,
        canVerify: setup.canContinue,
        onCode: notifier.setCode,
        onVerify: next,
        onResend: () async {
          final sent = await notifier.resendCode();
          if (context.mounted) {
            designToast(
              context,
              tr(sent ? 'onboarding.verify.resent' : 'workspaces.try_again'),
            );
          }
        },
        onWrongEmail: notifier.wrongEmail,
      ),
    };
    // Verify your email has its own heading and button, as on the web.
    final verifying = step == ProfileSetupStep.verify;
    final buttonText = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: 15.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -.08,
    );

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!isProfile) {
          notifier.previousStep();
        } else if (restarted && !setup.saving) {
          leave();
        }
      },
      child: Scaffold(
        backgroundColor: context.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Row(
                      spacing: 12,
                      children: [
                        SizedBox.square(
                          dimension: 44,
                          child: IconButton(
                            tooltip: tr('common.back'),
                            icon: const Icon(TmsIcons.chevronBack, size: 18),
                            onPressed: setup.saving ? null : back,
                            style: IconButton.styleFrom(
                              foregroundColor: context.foreground,
                              backgroundColor: context.panel,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: context.outline),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: (step.index + 2) / 4,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                            backgroundColor: context.raised,
                            color: DesignColor.purple,
                          ),
                        ),
                        Text(
                          tr(
                            'onboarding.step_of_four',
                            namedArgs: {
                              'step': NumberFormat.decimalPattern(
                                context.locale.toString(),
                              ).format(step.index + 2),
                            },
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.profileSetupMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(step),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: DesignMotion.duration(
                          context,
                          DesignMotion.object,
                        ),
                        curve: DesignMotion.curve,
                        builder: (context, progress, child) => Opacity(
                          opacity: progress,
                          child: Transform.translate(
                            offset: Offset(30 * (1 - progress), 0),
                            child: child,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: verifying
                              ? [body]
                              : SlideUpEntrance.staggered([
                                  Text(
                                    caption.toUpperCase(),
                                    style: TextStyle(
                                      color: context.profileSetupMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                      height: 1.12,
                                      letterSpacing: -.7,
                                    ),
                                  ),
                                  SizedBox(height: isProfile ? 22 : 10),
                                  body,
                                ]),
                        ),
                      ),
                    ),
                  ),
                  if (!verifying)
                    ProfileSetupButtons(
                      setup: setup,
                      style: buttonText,
                      onNext: next,

                      onSkip: () => next(skip: true),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
