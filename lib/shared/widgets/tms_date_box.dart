import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tms_icons.dart';
import 'tms_picker_box.dart';

/// A date box that opens the date picker, with a clear button when
/// [onClear] is set. [empty] shows until a day is picked.
class TmsDateBox extends StatelessWidget {
  const TmsDateBox({
    super.key,
    required this.value,
    required this.empty,
    required this.enabled,
    required this.onPicked,
    this.onClear,
    this.firstDate,
  });

  final DateTime? value;

  /// The earliest day offered; a year back when null.
  final DateTime? firstDate;
  final String empty;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;
  final VoidCallback? onClear;

  Future<void> _pick(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = firstDate ?? DateTime(today.year - 1);
    final last = DateTime(today.year + 3);
    final initial = value ?? (first.isAfter(today) ? first : today);
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      // A date already picked is offered even when it's outside the range.
      firstDate: initial.isBefore(first) ? initial : first,
      lastDate: initial.isAfter(last) ? initial : last,
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null) onPicked(day);
  }

  @override
  Widget build(BuildContext context) => TmsPickerBox(
    icon: TmsIcons.calendar,
    text: switch (value) {
      final day? => DateFormat.yMMMEd(context.locale.toString()).format(day),
      null => empty,
    },
    onTap: () {
      if (enabled) _pick(context);
    },
    onClear: enabled ? onClear : null,
    clearLabel: context.tr('common.clear_date'),
  );
}
