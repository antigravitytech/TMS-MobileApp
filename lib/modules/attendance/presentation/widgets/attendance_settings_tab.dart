import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../admin/presentation/widgets/admin_ui.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/attendance_settings_controller.dart';
import '../../domain/attendance.dart';
import '../../domain/attendance_settings.dart';
import 'attendance_settings_lists.dart';
import 'attendance_settings_people.dart';

/// The admins' clock-in rules: when the day starts, what counts as late,
/// where people can clock in from, and the holidays.
class AttendanceSettingsTab extends ConsumerStatefulWidget {
  const AttendanceSettingsTab({super.key});
  @override
  ConsumerState<AttendanceSettingsTab> createState() =>
      _AttendanceSettingsTabState();
}

class _AttendanceSettingsTabState extends ConsumerState<AttendanceSettingsTab> {
  AttendanceSettings? _edit;
  var _busy = false;
  String? _error;

  String t(String key) => context.tr('attendance.settings.$key');

  void _set(AttendanceSettings next) => setState(() {
    _edit = next;
    _error = null;
  });

  Future<void> _save(AttendanceSettings s) async {
    final error = attendanceSettingsError(s);
    if (error != null) return setState(() => _error = context.tr(error));
    setState(() => _busy = true);
    try {
      await ref.read(attendanceSettingsProvider.notifier).save(s);
      if (!mounted) return;
      setState(() => _edit = null);
      designToast(context, t('saved'));
    } catch (e) {
      if (mounted) {
        designToast(
          context,
          e is AttendanceRefused ? e.detail : taskErrorMessage(context, e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _time(String label, String value, ValueChanged<String>? onPicked) =>
      TmsFormSection(
        label: label,
        child: TmsPickerBox(
          icon: TmsIcons.clock,
          text: value,
          onTap: () async {
            if (onPicked == null) return;
            final p = value.split(':');
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(
                hour: int.tryParse(p.first) ?? 9,
                minute: int.tryParse(p.elementAtOrNull(1) ?? '') ?? 0,
              ),
            );
            if (picked == null) return;
            String two(int n) => n.toString().padLeft(2, '0');
            onPicked('${two(picked.hour)}:${two(picked.minute)}');
          },
        ),
      );

  Widget _choices(
    String label,
    List<int> values,
    int selected,
    String Function(int) text,
    ValueChanged<int>? onTap,
  ) => TmsFormSection(
    label: label,
    child: TmsChipRow(
      padding: 0,
      children: [
        for (final v in values)
          TmsChip(
            label: text(v),
            compact: true,
            selected: v == selected,
            onTap: onTap == null ? null : () => onTap(v),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(attendanceSettingsProvider);
    final loaded = async.value;
    if (loaded == null) {
      return async.hasError
          ? AdminError(
              message: async.error is AttendanceRefused
                  ? (async.error! as AttendanceRefused).detail
                  : taskErrorMessage(context, async.error),
              onRetry: () => ref.invalidate(attendanceSettingsProvider),
            )
          : const AdminLoading();
    }
    final s = _edit ?? loaded;
    final can = s.canEdit;
    final locale = context.locale.toString();
    String minutes(int m) => context.plural('attendance.settings.minutes', m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        if (!can) DesignLabel(t('read_only')),
        DesignSection(
          children: [
            AdminSwitch(
              title: t('enabled'),
              subtitle: t('enabled_body'),
              value: s.enabled,
              onChanged: can ? (v) => _set(s.set('enabled', v)) : null,
            ),
            AdminSwitch(
              title: t('geofence'),
              subtitle: t('geofence_body'),
              value: s.geofence,
              onChanged: can ? (v) => _set(s.set('geofence_enabled', v)) : null,
            ),
            AdminSwitch(
              title: t('wifi'),
              subtitle: t('wifi_body'),
              value: s.wifi,
              onChanged: can ? (v) => _set(s.set('wifi_enabled', v)) : null,
            ),
            if (s.geofence && s.wifi)
              AdminSwitch(
                title: t('require_all'),
                subtitle: t('require_all_body'),
                value: s.requireAll,
                onChanged: can
                    ? (v) => _set(s.set('require', v ? 'all' : 'any'))
                    : null,
              ),
          ],
        ),
        DesignTitle(t('schedule')),
        KitSegment<bool>(
          values: const [false, true],
          selected: s.flexible,
          label: (f) => t(f ? 'flexible' : 'strict'),
          onChanged: can
              ? (f) => _set(s.setSchedule('mode', f ? 'flexible' : 'strict'))
              : null,
        ),
        DesignLabel(t(s.flexible ? 'flexible_body' : 'strict_body')),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: _time(
                t(s.flexible ? 'start_from' : 'start'),
                s.start,
                can ? (v) => _set(s.setSchedule('start', v)) : null,
              ),
            ),
            if (s.flexible)
              Expanded(
                child: _time(
                  t('start_until'),
                  s.startUntil,
                  can ? (v) => _set(s.setSchedule('start_until', v)) : null,
                ),
              ),
          ],
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: _time(
                t(s.flexible ? 'end_from' : 'end'),
                s.end,
                can ? (v) => _set(s.setSchedule('end', v)) : null,
              ),
            ),
            if (s.flexible)
              Expanded(
                child: _time(
                  t('end_until'),
                  s.endUntil,
                  can ? (v) => _set(s.setSchedule('end_until', v)) : null,
                ),
              ),
          ],
        ),
        _choices(
          t('grace'),
          const [0, 5, 10, 15, 30],
          s.graceMinutes,
          minutes,
          can ? (v) => _set(s.setSchedule('grace_minutes', v)) : null,
        ),
        _choices(
          t('early'),
          const [0, 15, 30, 60],
          s.earlyMinutes,
          minutes,
          can ? (v) => _set(s.setSchedule('early_minutes', v)) : null,
        ),
        _time(
          t('absent_after'),
          s.absentAfter,
          can ? (v) => _set(s.setSchedule('absent_after', v)) : null,
        ),
        TmsFormSection(
          label: t('days'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, day) in weekdays.indexed)
                TmsChip(
                  // 2024-01-01 was a Monday.
                  label: DateFormat.E(locale).format(DateTime(2024, 1, i + 1)),
                  compact: true,
                  selected: s.days.contains(day),
                  onTap: can
                      ? () => _set(
                          s.setSchedule('working_days', [
                            for (final d in weekdays)
                              if ((d == day) != s.days.contains(d)) d,
                          ]),
                        )
                      : null,
                ),
            ],
          ),
        ),
        DesignTitle(t('lateness')),
        DesignSection(
          children: [
            AdminSwitch(
              title: t('lateness_alerts'),
              subtitle: t('lateness_body'),
              value: s.latenessAlerts,
              onChanged: can ? (v) => _set(s.setLateness('enabled', v)) : null,
            ),
            if (s.latenessAlerts)
              AdminSwitch(
                title: t('notify_manager'),
                value: s.notifyManager,
                onChanged: can
                    ? (v) => _set(s.setLateness('notify_line_manager', v))
                    : null,
              ),
          ],
        ),
        if (s.latenessAlerts) ...[
          _choices(
            t('max_late'),
            const [3, 5, 10],
            s.maxLate,
            (v) => '$v',
            can ? (v) => _set(s.setLateness('max_late', v)) : null,
          ),
          KitSegment<bool>(
            values: const [true, false],
            selected: s.perWeek,
            label: (w) => t(w ? 'per_week' : 'per_month'),
            onChanged: can
                ? (w) => _set(s.setLateness('period', w ? 'week' : 'month'))
                : null,
          ),
        ],
        AttendancePlaces(settings: s, onChanged: can ? _set : null),
        AttendanceHolidays(settings: s, onChanged: can ? _set : null),
        AttendancePeople(settings: s, onChanged: can ? _set : null),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: DesignColor.red)),
        if (can && _edit != null)
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: TmsButton(
                  label: t('discard'),
                  outlined: true,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _edit = null;
                          _error = null;
                        }),
                ),
              ),
              Expanded(
                child: TmsButton(
                  label: t('save'),
                  busy: _busy,
                  onPressed: () => _save(s),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
