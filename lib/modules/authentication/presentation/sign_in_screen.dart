import 'package:easy_localization/easy_localization.dart';
import 'package:auto_route/auto_route.dart';
import '../../../shared/widgets/tms_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/application/live_home.dart';
import '../../../shared/animation/slide_up_entrance.dart';
import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../domain/account.dart';
import '../data/auth_repository.dart';
import '../application/account_session.dart';
import '../application/oauth_controller.dart';
import 'widgets/account_action_form.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_picker.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/sign_in_notifier.dart';
import 'widgets/sign_in_widgets.dart';
import '../../../shared/widgets/tms_text_field.dart';
import 'widgets/sign_in_loading.dart';
import 'widgets/sign_out.dart';
import 'awaiting_approval_screen.dart';

part 'widgets/sign_in_form.dart';
part 'widgets/sign_in_demo_section.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});
  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _remember = true;

  bool get _busy => ref.watch(signInProvider) == SignInStatus.busy;
  late final _defaults = ref.read(authRepositoryProvider).initialCredentials;
  late final _email = TextEditingController(text: _defaults.email);
  late final _password = TextEditingController(text: _defaults.password);
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _email.text;
    final password = _password.text;
    try {
      final result = await ref
          .read(signInProvider.notifier)
          .signIn(
            email: email,
            password: password,
            remember: _remember,
            delay: DesignMotion.duration(
              context,
              const Duration(milliseconds: 1100),
            ),
          );
      if (!mounted) return;
      switch (result) {
        case SignInResult.ignored:
          break;
        case SignInResult.invalidCredentials:
          designToast(
            context,
            context.tr('onboarding.enter_an_email_address_and_password'),
          );
        case SignInResult.awaitingApproval:
          // The waiting page takes over; nothing to commit for autofill yet.
          break;
        case SignInResult.preview:
          _showSignedIn();
        case SignInResult.authenticated:
          if (ModalRoute.isCurrentOf(context) == true &&
              email == _email.text &&
              password == _password.text) {
            // Commit the submitted credentials while both fields are attached.
            TextInput.finishAutofillContext(shouldSave: true);
          }
          _showSignedIn();
      }
    } on AccountFailure catch (error) {
      if (mounted) designToast(context, accountErrorMessage(context, error));
    }
  }

  void _forgotPassword() => context.router.pushPath(
    Uri(
      path: TmsRoute.forgotPassword.path,
      queryParameters: {
        if (_email.text.trim() case final email when email.isNotEmpty)
          'email': email,
      },
    ).toString(),
  );

  Future<void> _social(bool microsoft) async {
    if (!ref.read(environmentProvider).isLive) {
      _showSignedIn();
      return;
    }
    try {
      await ref
          .read(oauthControllerProvider)
          .start(microsoft ? OAuthProvider.microsoft : OAuthProvider.google);
    } on AccountFailure catch (error) {
      if (mounted) designToast(context, accountErrorMessage(context, error));
    } catch (_) {
      if (mounted) designToast(context, context.tr('network.errors.unknown'));
    }
  }

  void _toggleRemember() => setState(() => _remember = !_remember);
  void _showSignedIn() => ref.read(signInProvider.notifier).showSignedIn();

  Future<void> _demo(WorkspaceKind kind) async {
    final saved = await saveWorkspaceChange(
      context,
      () => ref.read(signInProvider.notifier).enterDemo(kind),
    );
    if (saved && mounted) TmsRoute.home.reset(context);
  }

  Future<void> _openAccount(Account account) async {
    try {
      final resume = await ref
          .read(accountSessionProvider.notifier)
          .shouldResumeOnboarding(account);
      if (!mounted) return;
      // Keep the loaded day alive while Home takes over, so it opens on the
      // data already shown here instead of loading (or flashing) again.
      final container = ProviderScope.containerOf(context, listen: false);
      final workspace = ref.read(activeLiveWorkspaceProvider);
      final held = [
        container.listen(accountWorkspacesProvider, (_, _) {}),
        if (workspace != null)
          container.listen(liveHomeProvider(workspace), (_, _) {}),
      ];
      (resume ? TmsRoute.profileSetup : TmsRoute.home).reset(context);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => WidgetsBinding.instance.addPostFrameCallback((_) {
          for (final sub in held) {
            sub.close();
          }
        }),
      );
    } catch (_) {
      if (mounted) {
        designToast(context, context.tr('authentication.restore_failed'));
      }
    }
  }

  /// How many sign-in loading steps are done: the account, its workspaces
  /// and the approved workspace's dashboard, the same data Home shows, so
  /// opening Home needs no second load. A failed load still counts as done;
  /// Home then shows the error and a retry.
  int _liveProgress() {
    final workspaces = ref.watch(accountWorkspacesProvider);
    if (workspaces.isLoading && !workspaces.hasValue) return 1;
    final workspace = ref.watch(activeLiveWorkspaceProvider);
    if (workspace == null) return 3;
    final dashboard = ref.watch(liveHomeProvider(workspace));
    return dashboard.isLoading && !dashboard.hasValue ? 2 : 3;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(signInProvider, (_, status) {
      if (status == SignInStatus.busy) FocusScope.of(context).unfocus();
    });
    final live = ref.watch(environmentProvider).isLive;
    final status = ref.watch(signInProvider);
    if (status == SignInStatus.awaitingApproval ||
        status == SignInStatus.declined) {
      final notifier = ref.read(signInProvider.notifier);
      return AwaitingApprovalScreen(
        declined: status == SignInStatus.declined,
        message: notifier.approvalDetail,
        onRefresh: notifier.checkApproval,
        onSignOut: () async {
          if (!await askSignOut(this.context) || !mounted) return;
          notifier.leaveApproval();
          TmsRoute.welcome.reset(this.context);
        },
      );
    }
    if (status == SignInStatus.signedIn) {
      final account = ref.watch(accountSessionProvider);
      if (account != null) {
        return SignInLoading(
          name: account.firstName,
          done: live ? _liveProgress() : 3,
          onDone: () => _openAccount(account),
        );
      }
      if (!live) {
        return SignInLoading(
          name: ref.watch(workspacePreviewProvider).firstName,
          done: 3,
          onDone: () => TmsRoute.home.reset(context),
        );
      }
    }
    final tr = context.tr;
    final muted = TextStyle(
      color: context.muted,
      fontSize: 12,
      letterSpacing: 0,
    );
    final actionStyle = TextButton.styleFrom(
      foregroundColor: context.lavender,
      padding: EdgeInsets.zero,
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontSize: 13.5, letterSpacing: 0),
    );
    // Pick the layout from the screen, not from the space the keyboard
    // leaves: on shorter iPhones the keyboard would cross the threshold,
    // rebuild the form and close the keyboard again.
    final screen = MediaQuery.of(context);
    final compact = screen.size.height - screen.viewPadding.vertical < 440;
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!compact) const SignInHeader(),
                Expanded(
                  child: AutofillGroup(
                    onDisposeAction: AutofillContextAction.cancel,
                    child: ListView(
                      padding: EdgeInsets.only(
                        top: compact ? 0 : 22,
                        bottom: 12,
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        if (compact) ...[
                          const SignInHeader(),
                          const SizedBox(height: 22),
                        ],
                        // Keyed so the fields keep their focus when the
                        // header moves into the list.
                        KeyedSubtree(
                          key: const ValueKey('sign-in-form'),
                          child: _signInForm(context, actionStyle, muted),
                        ),
                        const SizedBox(height: 28),
                        if (!live) _demoSection(context, muted),
                        const SizedBox(height: 15),
                        SlideUpEntrance.ordered(
                          order: 7,
                          child: Center(
                            child: TextButton(
                              style: actionStyle,
                              onPressed: () => TmsRoute.setup.open(context),
                              child: Text.rich(
                                TextSpan(
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    letterSpacing: 0,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: tr('sign_in.new_here'),
                                      style: TextStyle(color: context.muted),
                                    ),
                                    const TextSpan(text: ' '),
                                    TextSpan(
                                      text: tr('sign_in.create_account'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
