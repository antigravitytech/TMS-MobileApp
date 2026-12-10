import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../application/device_settings_controller.dart';
import '../domain/alert_preferences.dart';
import 'widgets/settings_ui.dart';

/// Settings › Sounds & alerts: a tone for each kind of update.
class AlertSettingsScreen extends ConsumerWidget {
  const AlertSettingsScreen({super.key});

  static const _looks = {
    'messages': (TmsIcons.chat, DesignColor.blue),
    'mentions': (TmsIcons.mention, DesignColor.purple),
    'notifications': (TmsIcons.notifications, DesignColor.amber),
    'tasks': (TmsIcons.checkCircle, DesignColor.green),
    'reminders': (TmsIcons.alarm, DesignColor.red),
    'birthdays': (TmsIcons.birthday, DesignColor.rose),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(alertPreferencesProvider);
    final notifier = ref.read(alertPreferencesProvider.notifier);
    final percent = NumberFormat.percentPattern(context.locale.toString());
    return DesignPage(
      title: context.tr('settings.alerts.title'),
      subtitle: context.tr('settings.alerts.subtitle'),
      subtitleBelow: true,
      gap: DesignSpace.section,
      children: [
        DesignLabel(context.tr('settings.alerts.intro')),
        SettingsGroup(
          children: [
            SettingsRow(
              title: context.tr('settings.alerts.play_sounds'),
              detail: context.tr('settings.alerts.play_sounds_hint'),
              leading: SettingsIcon(
                prefs.sound ? TmsIcons.volume : TmsIcons.volumeOff,
                DesignColor.teal,
                size: 40,
              ),
              trailing: SettingsToggle(
                label: context.tr('settings.alerts.play_sounds'),
                value: prefs.sound,
                onChanged: notifier.setSound,
              ),
            ),
            AnimatedOpacity(
              opacity: prefs.sound ? 1 : .45,
              duration: DesignMotion.duration(context, DesignMotion.fast),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 6),
                child: Row(
                  children: [
                    Text(
                      context.tr('settings.alerts.volume'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: DesignColor.purple,
                          thumbColor: DesignColor.purple,
                          inactiveTrackColor: context.outline,
                          overlayColor: DesignColor.purple.withValues(
                            alpha: .14,
                          ),
                          trackHeight: 4,
                        ),
                        child: Slider(
                          value: prefs.volume,
                          divisions: 20,
                          semanticFormatterCallback: percent.format,
                          label: percent.format(prefs.volume),
                          onChanged: prefs.sound ? notifier.dragVolume : null,
                          onChangeEnd: prefs.sound
                              ? (_) => notifier.saveVolume()
                              : null,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        percent.format(prefs.volume),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: context.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SettingsRow(
              title: context.tr('settings.alerts.vibrate'),
              detail: context.tr('settings.alerts.vibrate_hint'),
              leading: const SettingsIcon(
                TmsIcons.vibrate,
                DesignColor.purple,
                size: 40,
              ),
              trailing: SettingsToggle(
                label: context.tr('settings.alerts.vibrate'),
                value: prefs.vibrate,
                onChanged: notifier.setVibrate,
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsHeading(context.tr('settings.alerts.which_events')),
            SettingsGroup(
              children: [
                for (final event in alertEvents.keys)
                  _EventRow(
                    event: event,
                    prefs: prefs,
                    icon: _looks[event]!.$1,
                    color: _looks[event]!.$2,
                    onPlay: () => notifier.preview(event),
                    onChanged: (on) => notifier.setEvent(event, on),
                  ),
              ],
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(TmsIcons.info, size: 16, color: context.muted),
            Expanded(
              child: DesignLabel(context.tr('settings.alerts.background_note')),
            ),
          ],
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.prefs,
    required this.icon,
    required this.color,
    required this.onPlay,
    required this.onChanged,
  });
  final String event;
  final AlertPreferences prefs;
  final IconData icon;
  final Color color;
  final VoidCallback onPlay;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final title = context.tr('settings.alerts.events.$event');
    return SettingsRow(
      enabled: prefs.sound,
      title: title,
      detail: context.tr('settings.alerts.events.${event}_hint'),
      leading: SettingsIcon(icon, color, size: 40),
      trailing: IgnorePointer(
        ignoring: !prefs.sound,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PlayButton(
              label: context.tr(
                'settings.alerts.play_sound_of',
                namedArgs: {'name': title},
              ),
              onPlay: onPlay,
            ),
            SettingsToggle(
              label: title,
              value: !prefs.muted.contains(event),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// Plays a tone; its icon fills briefly so the tap is acknowledged.
class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.label, required this.onPlay});
  final String label;
  final VoidCallback onPlay;
  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  Timer? _timer;
  bool _playing = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _play() {
    widget.onPlay();
    _timer?.cancel();
    setState(() => _playing = true);
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: widget.label,
    onPressed: _play,
    style: IconButton.styleFrom(
      backgroundColor: _playing
          ? DesignColor.purple.withValues(alpha: .18)
          : Colors.transparent,
    ),
    icon: AnimatedSwitcher(
      duration: DesignMotion.duration(context, DesignMotion.fast),
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: Icon(
        _playing ? TmsIcons.playFilled : TmsIcons.playOutline,
        key: ValueKey(_playing),
        size: 20,
        color: _playing ? context.lavender : context.muted,
      ),
    ),
  );
}
