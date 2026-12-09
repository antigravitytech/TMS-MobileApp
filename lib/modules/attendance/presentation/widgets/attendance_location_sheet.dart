import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/location_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/attendance_settings_controller.dart';
import '../../domain/attendance_settings.dart';

const _radii = [50, 100, 150, 300, 500];

/// Adds an office at the device's position, or edits one. Returns the
/// changed fields to upsert into `locations`, or null when cancelled.
Future<Map<String, dynamic>?> showLocationSheet(
  BuildContext context, {
  AttendanceLocation? location,
}) => designSheet<Map<String, dynamic>>(
  context,
  title: context.tr(
    location == null
        ? 'attendance.settings.add_location'
        : 'attendance.settings.edit_location',
  ),
  builder: (_) => _LocationForm(location),
);

class _LocationForm extends ConsumerStatefulWidget {
  const _LocationForm(this.location);
  final AttendanceLocation? location;
  @override
  ConsumerState<_LocationForm> createState() => _LocationFormState();
}

class _LocationFormState extends ConsumerState<_LocationForm> {
  late final _name = TextEditingController(text: widget.location?.name);
  late final _address = TextEditingController(text: widget.location?.address);
  late var _radius = widget.location?.radius ?? 150;
  DevicePosition? _here;
  var _locating = false;
  String? _error;

  String t(String key) => context.tr('attendance.settings.$key');

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    final here = await currentOfficePosition(ref);
    if (!mounted) return;
    setState(() {
      _locating = false;
      _here = here;
      if (here == null) _error = t('locate_failed');
    });
  }

  void _save() {
    final existing = widget.location;
    if (_name.text.trim().isEmpty) {
      return setState(() => _error = t('need_name'));
    }
    if (existing == null && _here == null) {
      return setState(() => _error = t('need_position'));
    }
    Navigator.pop(context, {
      // The server swaps a temporary id for a real one.
      'id': existing?.id ?? 'new-${DateTime.now().microsecondsSinceEpoch}',
      'name': _name.text.trim(),
      'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
      'radius_m': _radius,
      if (existing == null) ...{'kind': 'point', 'points': <Object>[]},
      if (_here case final h?) 'center': {'lat': h.lat, 'lng': h.lng},
    });
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.location?.area ?? false;
    final here = _here;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: t('location_name'),
          hint: t('location_name_hint'),
          controller: _name,
        ),
        TmsTextField(label: t('location_address'), controller: _address),
        if (area)
          DesignLabel(t('area_note'))
        else ...[
          TmsFormSection(
            label: t('radius_label'),
            child: TmsChipRow(
              padding: 0,
              children: [
                for (final r in _radii)
                  TmsChip(
                    label: context.tr(
                      'attendance.settings.metres',
                      namedArgs: {'m': '$r'},
                    ),
                    compact: true,
                    selected: _radius == r,
                    onTap: () => setState(() => _radius = r),
                  ),
              ],
            ),
          ),
          DesignSection(
            children: [
              DesignTile(
                icon: TmsIcons.locate,
                color: here == null ? null : DesignColor.green,
                title: t(
                  here == null
                      ? (widget.location == null ? 'use_here' : 'move_here')
                      : 'here_saved',
                ),
                subtitle: here == null
                    ? t('use_here_body')
                    : context.tr(
                        'attendance.settings.accuracy',
                        namedArgs: {'m': '${here.accuracy.round()}'},
                      ),
                trailing: _locating
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: _locating ? null : _locate,
              ),
            ],
          ),
        ],
        if (_error != null)
          Text(_error!, style: const TextStyle(color: DesignColor.red)),
        DesignButton(
          t(widget.location == null ? 'add' : 'done'),
          onPressed: _save,
        ),
      ],
    );
  }
}
