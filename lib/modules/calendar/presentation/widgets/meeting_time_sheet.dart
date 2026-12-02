part of 'book_meeting_sheet.dart';

typedef MeetingTime = ({DateTime start, DateTime end, String note});

/// Picks a new day and start time, keeping the meeting's length.
Future<MeetingTime?> showMeetingTimeSheet(
  BuildContext context, {
  required String title,
  required DateTime start,
  required Duration length,
}) => designSheet<MeetingTime>(
  context,
  title: title,
  builder: (_) => _MeetingTimeForm(start: start, length: length),
);

class _MeetingTimeForm extends StatefulWidget {
  const _MeetingTimeForm({required this.start, required this.length});
  final DateTime start;
  final Duration length;
  @override
  State<_MeetingTimeForm> createState() => _MeetingTimeFormState();
}

class _MeetingTimeFormState extends State<_MeetingTimeForm> {
  late var _start = widget.start.isBefore(DateTime.now())
      ? DateTime.now().add(const Duration(days: 1))
      : widget.start.add(const Duration(days: 1));
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _day() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateUtils.dateOnly(now),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(
      () => _start = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _start.hour,
        _start.minute,
      ),
    );
  }

  Future<void> _time() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (picked == null) return;
    setState(
      () => _start = DateTime(
        _start.year,
        _start.month,
        _start.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: TmsFormSection(
              label: context.tr('calendar.meeting.date'),
              child: TmsPickerBox(
                icon: TmsIcons.calendar,
                text: DateFormat(
                  'EEE, d MMM',
                  context.locale.toString(),
                ).format(_start),
                onTap: _day,
              ),
            ),
          ),
          Expanded(
            child: TmsFormSection(
              label: context.tr('calendar.meeting.start'),
              child: TmsPickerBox(
                icon: TmsIcons.clock,
                text: calendarTime(context, _start),
                onTap: _time,
              ),
            ),
          ),
        ],
      ),
      DesignLabel(calendarRange(context, _start, _start.add(widget.length))),
      TmsTextField(
        label: context.tr('calendar.meeting.note'),
        hint: context.tr('calendar.meeting.suggest_note'),
        controller: _note,
      ),
      TmsButton(
        label: context.tr('calendar.meeting.suggest_send'),
        trailingIcon: TmsIcons.send,
        onPressed: _start.isAfter(DateTime.now())
            ? () => Navigator.pop(context, (
                start: _start,
                end: _start.add(widget.length),
                note: _note.text.trim(),
              ))
            : null,
      ),
    ],
  );
}
