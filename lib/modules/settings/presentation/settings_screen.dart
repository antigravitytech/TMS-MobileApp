import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/device_auth_service.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../core/config/environment.dart';
import '../../../l10n/network_failure_localization.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chat/application/chat_manage.dart';
import '../../home/application/live_home.dart';
import '../../whatsapp/application/whatsapp_controller.dart';
import '../../whatsapp/domain/whatsapp_link.dart';
import '../../workspace/application/workspace_preview.dart';
import '../application/birthday_settings_controller.dart';
import '../application/device_settings_controller.dart';
import '../application/profile_settings_controller.dart';
import '../application/settings_controller.dart';
import '../data/settings_repository.dart';
import '../domain/app_language.dart';
import 'widgets/biometric_unlock.dart';
import 'widgets/settings_ui.dart';

part 'widgets/settings_rows.dart';
part 'widgets/settings_actions.dart';

/// Settings: a hub of my account, alerts and appearance. Each account and
/// alert row opens its own page.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool savingTheme = false;
  static const modes = [ThemeMode.dark, ThemeMode.light, ThemeMode.system];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workspacePreviewProvider);
    final live = ref.watch(environmentProvider).isLive;
    final account = live ? ref.watch(accountSessionProvider) : null;
    final notices = ref.watch(settingsNoticesProvider).value;
    final alerts = ref.watch(alertPreferencesProvider);
    final blocked = live
        ? ref.watch(chatBlockedProvider).value?.length ?? 0
        : ref.watch(blockedPeopleProvider).length;
    final whatsApp = ref.watch(whatsAppLinkProvider).value;
    final initials =
        [
              account?.firstName ?? state.firstName,
              account?.lastName ?? state.lastName,
            ]
            .where((name) => name.isNotEmpty)
            .map((name) => name.characters.first.toUpperCase())
            .join();
    const gap = SizedBox(height: 22);
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: Row(
                    spacing: 10,
                    children: [
                      DesignIcon(
                        icon: TmsIcons.chevronBack,
                        label: context.tr('common.back'),
                        onPressed: () async {
                          if (!await context.router.maybePop() &&
                              context.mounted) {
                            TmsRoute.more.reset(context);
                          }
                        },
                      ),
                      Expanded(
                        child: Text(
                          context.tr('common.settings'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    children: [
                      SettingsHeading(context.tr('settings.account')),
                      SettingsGroup(
                        children: [
                          SettingsRow(
                            title: context.tr('common.profile'),
                            detail: context.tr(
                              'settings.name_photo_job_title_department',
                            ),
                            leading: Hero(
                              tag: 'settings-avatar',
                              child: SettingsAvatar(
                                initials: initials,
                                bytes: live
                                    ? null
                                    : ref.watch(previewPhotoProvider),
                                url: account?.photo,
                              ),
                            ),
                            onTap: () => TmsRoute.profileSettings.open(context),
                          ),
                          SettingsRow(
                            title: context.tr('settings.password_email'),
                            detail: account?.email ?? 'chioma@acmegroup.com',
                            leading: SettingsIcon(
                              TmsIcons.lock,
                              context.lavender,
                            ),
                            onTap: () =>
                                TmsRoute.securitySettings.open(context),
                          ),
                          SettingsRow(
                            title: context.tr('common.birthday'),
                            detail: _birthday(context),
                            leading: const SettingsIcon(
                              TmsIcons.birthday,
                              DesignColor.red,
                            ),
                            onTap: () =>
                                TmsRoute.birthdaySettings.open(context),
                          ),
                          SettingsRow(
                            title: context.tr('whatsapp.title'),
                            detail: switch (whatsApp) {
                              final link? => context.tr(
                                'whatsapp.row_linked',
                                namedArgs: {
                                  'phone': prettyWhatsAppPhone(link.phone),
                                },
                              ),
                              null => context.tr('whatsapp.row_off'),
                            },
                            leading: const SettingsIcon(
                              TmsIcons.chat,
                              DesignColor.green,
                            ),
                            onTap: () =>
                                TmsRoute.whatsappSettings.open(context),
                          ),
                        ],
                      ),
                      gap,
                      SettingsHeading(context.tr('common.notifications')),
                      SettingsGroup(
                        children: [
                          for (final key in settingsNotices)
                            SettingsRow(
                              title: context.tr('settings.$key'),
                              detail: context.tr(
                                'settings.notification_details.$key',
                              ),
                              trailing: SettingsToggle(
                                label: context.tr('settings.$key'),
                                value: notices?[key] ?? false,
                                onChanged: notices == null
                                    ? null
                                    : (value) => _notice(context, key, value),
                              ),
                            ),
                          SettingsRow(
                            title: context.tr('settings.events_row'),
                            detail: context.tr('settings.events_row_detail'),
                            leading: const SettingsIcon(
                              TmsIcons.notifications,
                              DesignColor.amber,
                            ),
                            onTap: () =>
                                TmsRoute.notificationSettings.open(context),
                          ),
                          SettingsRow(
                            title: context.tr('settings.alerts.title'),
                            detail: alerts.sound
                                ? context.tr(
                                    'settings.alerts.summary_on',
                                    namedArgs: {
                                      'volume': NumberFormat.percentPattern(
                                        context.locale.toString(),
                                      ).format(alerts.volume),
                                    },
                                  )
                                : context.tr('settings.alerts.summary_off'),
                            leading: SettingsIcon(
                              alerts.sound
                                  ? TmsIcons.volume
                                  : TmsIcons.volumeOff,
                              DesignColor.teal,
                            ),
                            onTap: () => TmsRoute.alertSettings.open(context),
                          ),
                        ],
                      ),
                      gap,
                      SettingsHeading(context.tr('settings.appearance')),
                      _ThemeSegments(
                        mode: ref.watch(appThemeModeProvider),
                        select: (mode) => _theme(context, mode),
                      ),
                      const SizedBox(height: 10),
                      SettingsGroup(
                        children: [
                          SettingsRow(
                            title: context.tr('settings.language'),
                            leading: const SettingsIcon(
                              TmsIcons.language,
                              DesignColor.blue,
                            ),
                            trailing: DesignLabel(
                              appLanguages
                                  .firstWhere(
                                    (l) =>
                                        l.code == context.locale.languageCode,
                                    orElse: () => appLanguages.first,
                                  )
                                  .native,
                            ),
                            onTap: () => TmsRoute.language.open(context),
                          ),
                          if (ref.watch(deviceAuthServiceProvider).supported)
                            const BiometricUnlockSetting(),
                        ],
                      ),
                      gap,
                      SettingsHeading(context.tr('settings.privacy')),
                      SettingsGroup(
                        children: [
                          SettingsRow(
                            title: context.tr('settings.blocked.title'),
                            detail: blocked == 0
                                ? context.tr('settings.blocked.none')
                                : context.plural(
                                    'settings.blocked.count',
                                    blocked,
                                  ),
                            leading: const SettingsIcon(
                              TmsIcons.blocked,
                              DesignColor.rose,
                            ),
                            onTap: () => TmsRoute.blockedPeople.open(context),
                          ),
                        ],
                      ),
                      gap,
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DesignColor.red,
                          side: BorderSide(color: context.outline),
                          minimumSize: const Size(0, 52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _signOut(context),
                        child: Text(context.tr('common.sign_out')),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: DesignColor.red,
                        ),
                        onPressed: () => TmsRoute.deleteAccount.open(context),
                        child: Text(
                          context.tr('settings.delete_account.title'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: DesignLabel(
                          context.tr(
                            'settings.sabi_pipu_tms_workspace',
                            namedArgs: {
                              'workspace': live
                                  ? ref
                                            .watch(activeLiveWorkspaceProvider)
                                            ?.name ??
                                        ''
                                  : state.workspace,
                            },
                          ),
                        ),
                      ),
                    ],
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
