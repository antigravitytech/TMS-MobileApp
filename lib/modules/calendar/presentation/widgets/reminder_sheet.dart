import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../journal/application/journal_controller.dart';
import '../../../journal/domain/note.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/calendar_feed.dart';
import 'calendar_ui.dart';

/// Adds a reminder, or edits [note]'s. Reminders are journal notes.
Future<void> showReminderSheet(
  BuildContext context, {
  required DateTime day,
  JournalNote? note,
}) => designSheet<void>(
  context,
  title: context.tr(
    note == null ? 'calendar.reminder.title' : 'calendar.reminder.edit_title',
  ),
  builder: (_) => _ReminderForm(day: day, note: note),
);

class _ReminderForm extends ConsumerStatefulWidget {
  const _ReminderForm({required this.day, this.note});
  final DateTime day;
  final JournalNote? note;
  @override
  ConsumerState<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends ConsumerState<_ReminderForm> {
  late final _title = TextEditingController(
    text: widget.note == null
        ? ''
        : (widget.note!.title.isEmpty ? widget.note!.body : widget.note!.title),
  );
  late var _at =
      widget.note?.remindAt ?? journalReminderTime(widget.day, DateTime.now());
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _at.isBefore(now) ? now : _at,
      firstDate: DateUtils.dateOnly(now),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(
      () => _at = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _at.hour,
        _at.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (picked == null) return;
    setState(
      () => _at = DateTime(
        _at.year,
        _at.month,
        _at.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      return setState(
        () => _error = context.tr('calendar.reminder.need_title'),
      );
    }
    if (!_at.isAfter(DateTime.now())) {
      return setState(() => _error = context.tr('calendar.reminder.future'));
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final journal = ref.read(journalProvider.notifier);
    try {
      final note = widget.note;
      if (note == null) {
        await journal.create((
          title: title,
          body: '',
          color: 'amber',
          remindAt: _at,
        ));
      } else {
        await journal.edit(note, (
          title: title,
          body: note.body,
          color: note.color,
          remindAt: _at,
        ));
      }
      if (!mounted) return;
      ref.invalidate(calendarFeedProvider);
      Navigator.pop(context);
      designToast(context, context.tr('calendar.reminder.saved'));
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      DesignLabel(context.tr('calendar.reminder.desc')),
      TmsTextField(
        label: context.tr('calendar.reminder.what'),
        hint: context.tr('calendar.reminder.what_hint'),
        controller: _title,
        autofocus: widget.note == null,
        errorText: _error,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: TmsFormSection(
              label: context.tr('calendar.reminder.date'),
              child: TmsPickerBox(
                icon: TmsIcons.calendar,
                text: DateFormat(
                  'EEE, d MMM',
                  context.locale.toString(),
                ).format(_at),
                onTap: _pickDay,
              ),
            ),
          ),
          Expanded(
            child: TmsFormSection(
              label: context.tr('calendar.reminder.time'),
              child: TmsPickerBox(
                icon: TmsIcons.clock,
                text: calendarTime(context, _at),
                onTap: _pickTime,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      TmsButton(
        label: context.tr('calendar.reminder.save'),
        busy: _busy,
        onPressed: _save,
      ),
    ],
  );
}
