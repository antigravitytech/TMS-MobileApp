part of '../sign_in_screen.dart';

extension on _SignInScreenState {
  Widget _signInForm(
    BuildContext context,
    ButtonStyle actionStyle,
    TextStyle muted,
  ) {
    final tr = context.tr;
    final environment = ref.watch(environmentProvider);
    final showSocial = !environment.isLive || environment.oauthCallback != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          SlideUpEntrance.ordered(
            order: 2,
            child: TmsTextField(
              label: tr('onboarding.email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: environment.isLive
                  ? const [AutofillHints.username, AutofillHints.email]
                  : null,
            ),
          ),
          SlideUpEntrance.ordered(
            order: 3,
            child: TmsTextField(
              label: tr('onboarding.password'),
              controller: _password,
              password: true,
              autofillHints: environment.isLive
                  ? const [AutofillHints.password]
                  : null,
              onSubmitted: (_) => _continue(),
            ),
          ),
          SlideUpEntrance.ordered(
            order: 3,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  checked: _remember,
                  child: InkWell(
                    onTap: _toggleRemember,
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
                        children: [
                          AnimatedContainer(
                            duration: DesignMotion.duration(
                              context,
                              DesignMotion.fast,
                            ),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: _remember
                                  ? DesignColor.purple
                                  : context.panel,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: _remember
                                    ? DesignColor.purple
                                    : context.outline,
                              ),
                            ),
                            child: _remember
                                ? const Icon(
                                    TmsIcons.check,
                                    color: DesignColor.ink,
                                    size: 16,
                                  )
                                : null,
                          ),
                          Text(
                            tr('onboarding.remember_me'),
                            style: const TextStyle(
                              fontSize: 13.5,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton(
                  style: actionStyle,
                  onPressed: _forgotPassword,
                  child: Text(tr('onboarding.forgot_password')),
                ),
              ],
            ),
          ),
          SlideUpEntrance.ordered(
            order: 4,
            child: TmsButton(
              label: tr('common.sign_in'),
              busyLabel: tr('onboarding.signing_you_in'),
              busy: _busy,
              onPressed: _continue,
            ),
          ),
          if (showSocial)
            SlideUpEntrance.ordered(
              order: 4,
              child: Row(
                spacing: 12,
                children: [
                  Expanded(child: Divider(color: context.outline)),
                  Text(tr('onboarding.or_continue_with'), style: muted),
                  Expanded(child: Divider(color: context.outline)),
                ],
              ),
            ),
          if (showSocial)
            SlideUpEntrance.ordered(
              order: 5,
              child: Row(
                spacing: 10,
                children: [
                  for (final microsoft in [true, false])
                    Expanded(
                      child: ProviderSignInButton(
                        microsoft: microsoft,
                        onPressed: _busy ? null : () => _social(microsoft),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
