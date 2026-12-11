import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/church_controller.dart';

/// Head counts per group for a service, and how many came for the first
/// time. Each count can be typed or stepped (groups in fives, first-timers
/// in ones). First-timers are already counted in their group, so they stay
/// out of the total.
///
/// [save] returns whether the counts were stored; live screens pass the
/// Church API write and previews the local controller.
Future<void> showAttendanceSheet(
  BuildContext context,
  WorkspaceRecord service,
  Future<bool> Function(Map<String, int> counts) save,
) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _AttendanceForm(service: service, save: save),
);

const _rows = [...attendanceGroups, 'firstTimers'];

class _AttendanceForm extends StatefulWidget {
  const _AttendanceForm({required this.service, required this.save});
  final WorkspaceRecord service;
  final Future<bool> Function(Map<String, int> counts) save;
  @override
  State<_AttendanceForm> createState() => _AttendanceFormState();
}

class _AttendanceFormState extends State<_AttendanceForm> {
  late final _counts = {
    for (final g in _rows)
      g: TextEditingController(text: '${widget.service.field(g)}'),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _counts.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _value(String g) => int.tryParse(_counts[g]!.text) ?? 0;

  void _step(String g, int delta) => setState(
    () => _counts[g]!.text = '${(_value(g) + delta).clamp(0, 100000)}',
  );

  Future<void> _save() async {
    final total = attendanceGroups.fold(0, (a, g) => a + _value(g));
    final done = context.tr(
      'church.attendance_saved',
      namedArgs: {'n': '$total', 'service': widget.service.title},
    );
    final failed = context.tr('workspaces.try_again');
    setState(() => _saving = true);
    final ok = await widget.save({for (final g in _rows) g: _value(g)});
    if (!mounted) return;
    setState(() => _saving = false);
    designToast(context, ok ? done : failed);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext sheet) {
    final total = attendanceGroups.fold(0, (a, g) => a + _value(g));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sheet.tr('church.record_attendance'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    widget.service.title,
                    style: TextStyle(fontSize: 12, color: sheet.muted),
                  ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: DesignMotion.fast,
              child: Text(
                '$total',
                key: ValueKey(total),
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final (i, g) in _rows.indexed) ...[
          if (i > 0)
            Divider(height: 1, color: sheet.foreground.withValues(alpha: .08)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    sheet.tr('church.groups.$g'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _Step('−', sheet.tr('church.less'), () {
                  _step(g, g == 'firstTimers' ? -1 : -5);
                }),
                SizedBox(
                  width: 60,
                  child: Semantics(
                    label: sheet.tr('church.groups.$g'),
                    child: TextField(
                      controller: _counts[g],
                      enabled: !_saving,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                _Step('+', sheet.tr('church.more'), () {
                  _step(g, g == 'firstTimers' ? 1 : 5);
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        TmsButton(
          label: sheet.tr('church.save_people', namedArgs: {'n': '$total'}),
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.sign, this.label, this.onTap);
  final String sign, label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.raised,
          border: Border.all(color: c.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ExcludeSemantics(
          child: Text(
            sign,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ),
  );
}
