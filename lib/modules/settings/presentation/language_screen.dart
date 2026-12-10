import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../l10n/network_failure_localization.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../application/language_selection.dart';
import '../application/settings_controller.dart';
import '../domain/app_language.dart';

/// Full-screen language picker opened from Settings.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  String _english(BuildContext context, AppLanguage l) =>
      l.english == null ? l.native : context.tr('language.names.${l.english}');

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    LanguageSelectionController actions,
    AppLanguage language,
  ) async {
    final supported = {
      for (final l in context.supportedLocales) l.languageCode,
    };
    switch (actions.pick(language, supported)) {
      case LanguagePick.unchanged:
        return;
      case LanguagePick.pending:
        designToast(
          context,
          context.tr(
            'language.coming_soon',
            namedArgs: {'language': language.native},
          ),
        );
      case LanguagePick.apply:
        await context.setLocale(Locale(language.code));
        // Signed out, the choice stays on the device until sign-in.
        if (!context.mounted ||
            !ref.read(environmentProvider).isLive ||
            ref.read(accountSessionProvider) == null) {
          return;
        }
        try {
          await ref.read(settingsActionsProvider).saveLanguage(language.code);
        } catch (error) {
          if (context.mounted) {
            designToast(
              context,
              error is AccountFailure
                  ? error.type.localizedMessage(context)
                  : context.tr('network.errors.unknown'),
            );
          }
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = languageSelectionProvider(context.locale.languageCode);
    final selection = ref.watch(provider);
    final actions = ref.read(provider.notifier);
    final languages = actions.visible((l) => _english(context, l));
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          DesignIcon(
                            icon: TmsIcons.chevronBack,
                            label: context.tr('common.back'),
                            onPressed: () async {
                              if (!await context.router.maybePop() &&
                                  context.mounted) {
                                TmsRoute.settings.reset(context);
                              }
                            },
                          ),
                          Text(
                            context.tr('settings.language'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      DesignLabel(context.tr('language.intro')),
                      const SizedBox(height: 14),
                      TextField(
                        onChanged: actions.search,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: context.tr('language.search'),
                          prefixIcon: const Icon(TmsIcons.search, size: 20),
                          filled: true,
                          fillColor: context.panel,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: context.outline),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: context.outline),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                if (languages.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.all(32),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: DesignLabel(context.tr('language.no_match')),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      0,
                      20,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    sliver: DecoratedSliver(
                      decoration: BoxDecoration(
                        color: context.panel,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: context.outline),
                      ),
                      sliver: SliverPadding(
                        padding: const EdgeInsets.all(6),
                        sliver: SliverList.separated(
                          itemCount: languages.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 2),
                          itemBuilder: (context, i) {
                            final l = languages[i];
                            return DesignEntrance(
                              order: i.clamp(0, 8),
                              child: _LanguageTile(
                                language: l,
                                english: _english(context, l),
                                selected: l.code == selection.code,
                                onTap: () => _pick(context, ref, actions, l),
                              ),
                            );
                          },
                        ),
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

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.language,
    required this.english,
    required this.selected,
    required this.onTap,
  });
  final AppLanguage language;
  final String english;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: AnimatedContainer(
          duration: DesignMotion.duration(context, DesignMotion.fast),
          curve: DesignMotion.curve,
          padding: const EdgeInsets.fromLTRB(15, 12, 14, 12),
          decoration: BoxDecoration(
            color: selected ? context.raised : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected
                  ? DesignColor.purple.withValues(alpha: .55)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: language.native,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          if (english != language.native)
                            TextSpan(
                              text: '  $english',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: context.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      language.greeting,
                      style: TextStyle(fontSize: 13, color: context.muted),
                    ),
                  ],
                ),
              ),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: DesignMotion.duration(context, DesignMotion.fast),
                curve: Curves.easeOutBack,
                child: const Icon(
                  TmsIcons.check,
                  size: 20,
                  color: DesignColor.purple,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
