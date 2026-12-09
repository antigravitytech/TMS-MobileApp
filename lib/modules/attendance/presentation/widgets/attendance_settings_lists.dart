import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/attendance_settings_controller.dart';
import '../../domain/attendance_settings.dart';
import 'attendance_location_sheet.dart';

/// The office locations and Wi-Fi networks people can clock in from.
/// An office is added at the device's position with a radius; areas drawn
/// on the web keep their shape.
class AttendancePlaces extends StatelessWidget {
  const AttendancePlaces({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final AttendanceSettings settings;
  final ValueChanged<AttendanceSettings>? onChanged;

  Future<void> _addNetwork(BuildContext context) async {
    String t(String key) => context.tr('attendance.settings.$key');
    final name = TextEditingController(), ips = TextEditingController();
    String? error;
    final ok = await designSheet<bool>(
      context,
      title: t('add_network'),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(label: t('network_name'), controller: name),
            TmsTextField(
              label: t('network_ips'),
              hint: '102.89.4.17',
              controller: ips,
              errorText: error,
            ),
            DesignLabel(t('network_ips_hint')),
            DesignButton(
              t('add'),
              onPressed: () {
                final list = _ips(ips.text);
                if (name.text.trim().isEmpty) {
                  return update(() => error = t('need_name'));
                }
                if (list.isEmpty || !list.every(validIp)) {
                  return update(() => error = t('bad_ip'));
                }
                Navigator.pop(sheet, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      onChanged!(
        settings.addTo('networks', {
          'id': 'net-${DateTime.now().microsecondsSinceEpoch}',
          'name': name.text.trim(),
          'ip_addresses': _ips(ips.text),
        }),
      );
    }
    name.dispose();
    ips.dispose();
  }

  static List<String> _ips(String text) => [
    for (final ip in text.split(RegExp(r'[,;\s]+')))
      if (ip.trim().isNotEmpty) ip.trim(),
  ];

  @override
  Widget build(BuildContext context) {
    String t(String key) => context.tr('attendance.settings.$key');
    final s = settings;
    Widget remove(String list, String id) => KitIconButton(
      icon: TmsIcons.delete,
      tooltip: t('remove'),
      onPressed: () => onChanged!(s.removeFrom(list, id)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          t('locations'),
          action: onChanged == null ? null : t('add_location'),
          onTap: () async {
            final item = await showLocationSheet(context);
            if (item != null) onChanged!(s.upsert('locations', item));
          },
        ),
        if (s.locations.isEmpty) DesignLabel(t('no_locations')),
        if (s.locations.isNotEmpty)
          DesignSection(
            children: [
              for (final l in s.locations)
                DesignTile(
                  icon: TmsIcons.location,
                  title: l.name,
                  subtitle: l.area
                      ? l.address
                      : context.tr(
                          'attendance.settings.radius',
                          namedArgs: {'m': '${l.radius}', 'place': l.address},
                        ),
                  trailing: onChanged == null
                      ? null
                      : remove('locations', l.id),
                  onTap: onChanged == null
                      ? null
                      : () async {
                          final item = await showLocationSheet(
                            context,
                            location: l,
                          );
                          if (item != null) {
                            onChanged!(s.upsert('locations', item));
                          }
                        },
                ),
            ],
          ),
        DesignTitle(
          t('networks'),
          action: onChanged == null ? null : t('add_network'),
          onTap: () => _addNetwork(context),
        ),
        if (s.networks.isEmpty) DesignLabel(t('no_networks')),
        if (s.networks.isNotEmpty)
          DesignSection(
            children: [
              for (final n in s.networks)
                DesignTile(
                  icon: TmsIcons.wifi,
                  title: n.name,
                  subtitle: n.ips.join(', '),
                  trailing: onChanged == null ? null : remove('networks', n.id),
                ),
            ],
          ),
      ],
    );
  }
}

/// Public holidays to observe, plus the workspace's own days off.
class AttendanceHolidays extends StatelessWidget {
  const AttendanceHolidays({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final AttendanceSettings settings;
  final ValueChanged<AttendanceSettings>? onChanged;

  Future<void> _add(BuildContext context) async {
    String t(String key) => context.tr('attendance.settings.$key');
    final name = TextEditingController();
    DateTime? date;
    String? error;
    final ok = await designSheet<bool>(
      context,
      title: t('add_holiday'),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(
              label: t('holiday_name'),
              controller: name,
              errorText: error,
            ),
            TmsFormSection(
              label: t('holiday_date'),
              child: TmsPickerBox(
                icon: TmsIcons.calendar,
                text: date == null
                    ? t('pick_date')
                    : DateFormat.yMMMd(context.locale.toString()).format(date!),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: sheet,
                    initialDate: now,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 2),
                  );
                  if (picked != null) update(() => date = picked);
                },
              ),
            ),
            DesignButton(
              t('add'),
              onPressed: () => name.text.trim().isEmpty || date == null
                  ? update(() => error = t('need_holiday'))
                  : Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    );
    if (ok == true && date != null) {
      final d = date!;
      String two(int n) => n.toString().padLeft(2, '0');
      onChanged!(
        settings.addTo('holidays', {
          'id': 'hol-${d.microsecondsSinceEpoch}',
          'date': '${d.year}-${two(d.month)}-${two(d.day)}',
          'name': name.text.trim(),
          'source': 'custom',
          'observed': true,
        }),
      );
    }
    name.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String key) => context.tr('attendance.settings.$key');
    final s = settings;
    final today = DateUtils.dateOnly(DateTime.now());
    final upcoming = [
      for (final h in s.holidays)
        if (!h.date.isBefore(today)) h,
    ];
    final format = DateFormat.MMMEd(context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          t('holidays'),
          action: onChanged == null ? null : t('add_holiday'),
          onTap: () => _add(context),
        ),
        if (upcoming.isEmpty) DesignLabel(t('no_holidays')),
        if (upcoming.isNotEmpty)
          DesignSection(
            children: [
              for (final h in upcoming)
                DesignTile(
                  icon: TmsIcons.celebration,
                  color: h.observed ? DesignColor.green : context.muted,
                  title: h.name,
                  subtitle:
                      '${format.format(h.date)} · '
                      '${t(h.source == 'custom' ? 'custom' : 'public')}',
                  trailing: onChanged == null
                      ? null
                      : h.source == 'custom'
                      ? KitIconButton(
                          icon: TmsIcons.delete,
                          tooltip: t('remove'),
                          onPressed: () =>
                              onChanged!(s.removeFrom('holidays', h.id)),
                        )
                      : Switch.adaptive(
                          value: h.observed,
                          activeThumbColor: DesignColor.purple,
                          onChanged: (v) => onChanged!(
                            s.updateIn('holidays', h.id, 'observed', v),
                          ),
                        ),
                ),
            ],
          ),
      ],
    );
  }
}
