import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../authentication/domain/account.dart';
import '../../whatsapp/application/whatsapp_controller.dart';
import '../application/notification_preferences_controller.dart';
import '../domain/notification_preferences.dart';
import 'widgets/settings_ui.dart';

/// Settings › Notifications: in-app and email for each event, and the
/// daily digest.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  static const _icons = {
    'work': TmsIcons.checkSquare,
    'people': TmsIcons.people,
    'routines': TmsIcons.repeat,
  };

  Future<void> _save(BuildContext context, Future<void> Function() save) async {
    try {
      await save();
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

  Future<void> _time(
    BuildContext context,
    NotificationPreferencesNotifier notifier,
    String current,
  ) async {
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      helpText: context.tr('settings.notices.digest_time'),
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 9,
        minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
      ),
    );
    if (picked == null || !context.mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    await _save(
      context,
      () =>
          notifier.setDigest(time: '${two(picked.hour)}:${two(picked.minute)}'),
    );
  }

  String _clock(BuildContext context, String hhmm) {
    final parts = hhmm.split(':');
    return DateFormat.jm(context.locale.toString()).format(
      DateTime(
        2024,
        1,
        1,
        int.tryParse(parts.first) ?? 9,
        int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationPreferencesProvider);
    final notifier = ref.read(notificationPreferencesProvider.notifier);
    final prefs = async.value;
    // The WhatsApp column only means something once a number is linked.
    final whatsApp = ref.watch(whatsAppLinkProvider).value != null;
    return DesignPage(
      title: context.tr('common.notifications'),
      subtitle: context.tr('settings.notices.subtitle'),
      subtitleBelow: true,
      gap: DesignSpace.section,
      children: [
        if (prefs == null && async.hasError)
          _LoadError(
            message: async.error is AccountFailure
                ? (async.error! as AccountFailure).type.localizedMessage(
                    context,
                  )
                : context.tr('network.errors.unknown'),
            onRetry: () => ref.invalidate(notificationPreferencesProvider),
          )
        else if (prefs == null)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          for (final MapEntry(key: group, value: events)
              in notificationEventGroups.entries)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsHeading(
                  context.tr('settings.notices.groups.$group'),
                  icon: _icons[group],
                ),
                SettingsGroup(
                  children: [
                    _ChannelHeader(whatsApp: whatsApp),
                    for (final event in events)
                      _EventRow(
                        label: context.tr('settings.notices.events.$event'),
                        channels: prefs.of(event),
                        onInApp: (on) => _save(
                          context,
                          () => notifier.setChannel(event, inApp: on),
                        ),
                        onEmail: (on) => _save(
                          context,
                          () => notifier.setChannel(event, email: on),
                        ),
                        onWhatsApp: whatsApp
                            ? (on) => _save(
                                context,
                                () => notifier.setChannel(event, whatsapp: on),
                              )
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsHeading(
                context.tr('settings.notices.digest_heading'),
                icon: TmsIcons.email,
              ),
              SettingsGroup(
                children: [
                  SettingsRow(
                    title: context.tr('settings.notices.digest'),
                    detail: context.tr('settings.notices.digest_body'),
                    trailing: SettingsToggle(
                      label: context.tr('settings.notices.digest'),
                      value: prefs.digestEnabled,
                      onChanged: (on) =>
                          _save(context, () => notifier.setDigest(enabled: on)),
                    ),
                  ),
                  SettingsRow(
                    enabled: prefs.digestEnabled,
                    title: context.tr('settings.notices.digest_time'),
                    detail: context.tr('settings.notices.digest_time_hint'),
                    trailing: Text(
                      _clock(context, prefs.digestTime),
                      style: TextStyle(
                        color: context.lavender,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    onTap: () => _time(context, notifier, prefs.digestTime),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The column labels above each group's switches.
class _ChannelHeader extends StatelessWidget {
  const _ChannelHeader({required this.whatsApp});
  final bool whatsApp;
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: context.muted,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: .4,
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 6),
        child: Row(
          children: [
            const Spacer(),
            SizedBox(
              width: 52,
              child: Text(
                context.tr('settings.notices.in_app'),
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
            SizedBox(
              width: 52,
              child: Text(
                context.tr('settings.notices.email'),
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
            if (whatsApp)
              SizedBox(
                width: 52,
                child: Text(
                  context.tr('settings.notices.whatsapp'),
                  textAlign: TextAlign.center,
                  style: style,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.label,
    required this.channels,
    required this.onInApp,
    required this.onEmail,
    this.onWhatsApp,
  });
  final String label;
  final NoticeChannels channels;
  final ValueChanged<bool> onInApp, onEmail;

  /// Null hides the WhatsApp switch: no number is linked.
  final ValueChanged<bool>? onWhatsApp;

  String _a11y(BuildContext context, String channel) => context.tr(
    'settings.notices.channel',
    namedArgs: {'event': label, 'channel': context.tr(channel)},
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
        ),
        SettingsToggle(
          compact: true,
          label: _a11y(context, 'settings.notices.in_app'),
          value: channels.inApp,
          onChanged: onInApp,
        ),
        SettingsToggle(
          compact: true,
          label: _a11y(context, 'settings.notices.email'),
          value: channels.email,
          onChanged: onEmail,
        ),
        if (onWhatsApp case final onWhatsApp?)
          SettingsToggle(
            compact: true,
            label: _a11y(context, 'settings.notices.whatsapp'),
            value: channels.whatsapp,
            onChanged: onWhatsApp,
          ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      DesignEmpty(
        context.tr('settings.notices.load_failed'),
        message,
        icon: TmsIcons.warning,
      ),
      DesignButton(
        context.tr('settings.retry'),
        secondary: true,
        icon: TmsIcons.repeat,
        onPressed: onRetry,
      ),
    ],
  );
}
