part of 'journal_screen.dart';

/// The design's note fill and edge colours, in [noteColors] order.
const _notePalette = [
  Color(0xff36354e),
  Color(0xff36403e),
  Color(0xff46333e),
  Color(0xff303d52),
  Color(0xff453e3a),
  Color(0xff2d2f3d),
];
const _noteEdges = [
  Color(0xff585382),
  Color(0xff597253),
  Color(0xff864c53),
  Color(0xff486a8d),
  Color(0xff826c48),
  Color(0xff505362),
];

int _paletteIndex(String color) =>
    noteColors.indexOf(color).clamp(0, _notePalette.length - 1);

/// Opens the composer, prefilled with [note] when editing it.
Future<NoteDraft?> _showJournalComposer(
  BuildContext context, {
  JournalNote? note,
  String? body,
}) => showTmsBottomSheet<NoteDraft>(
  context: context,
  backgroundColor: Colors.transparent,
  builder: (_) => _JournalComposer(note: note, body: body),
);

class _JournalComposer extends StatefulWidget {
  const _JournalComposer({this.note, this.body});

  final JournalNote? note;

  /// Words for a new note, such as a note dictated from the home mic.
  final String? body;

  @override
  State<_JournalComposer> createState() => _JournalComposerState();
}

class _JournalComposerState extends State<_JournalComposer> {
  late final _title = TextEditingController(text: widget.note?.title);
  late final _body = TextEditingController(
    text: widget.note?.body ?? widget.body,
  );
  late int _color = widget.note == null ? 0 : _paletteIndex(widget.note!.color);
  late DateTime? _remindAt = widget.note?.remindAt;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _dictate() async {
    FocusScope.of(context).unfocus();
    final words = await showVoiceCapture(
      context,
      dictation: true,
      copy: (
        title: 'journal.voice_note',
        prompt: 'journal.voice_prompt',
        finishing: 'journal.voice_finishing',
        unavailable: 'journal.voice_unavailable',
        failed: 'journal.voice_failed',
      ),
    );
    if (!mounted || words == null || words.isEmpty) return;
    final current = _body.text.trimRight();
    final text = current.isEmpty ? words : '$current $words';
    _body.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _pickReminder() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final current = _remindAt;
    final day = await showDatePicker(
      context: context,
      initialDate: current != null && current.isAfter(now) ? current : now,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (!mounted || day == null) return;
    final suggested = current != null && DateUtils.isSameDay(current, day)
        ? current
        : journalReminderTime(day, DateTime.now());
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(suggested),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToTimerEntryModeIcon: const Icon(TmsIcons.clock),
    );
    if (!mounted || time == null) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    // The server only accepts future reminders.
    setState(
      () => _remindAt = at.isAfter(DateTime.now())
          ? at
          : journalReminderTime(day, DateTime.now()),
    );
  }

  void _save() => Navigator.pop<NoteDraft>(context, (
    title: _title.text.trim().isEmpty
        ? context.tr('journal.untitled')
        : _title.text.trim(),
    body: _body.text.trim(),
    color: noteColors[_color],
    remindAt: _remindAt,
  ));

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.white70),
    isDense: true,
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
  );

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: DesignMotion.duration(context, DesignMotion.fast),
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .6,
      ),
      child: Material(
        color: _notePalette[_color],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .32),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                TextField(
                  cursorColor: Colors.white,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: _decoration(context.tr('common.title')),
                  controller: _title,
                ),
                const Divider(height: 1, color: Colors.white24),
                TextField(
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white),
                  minLines: 6,
                  maxLines: 12,
                  controller: _body,
                  decoration: _decoration(context.tr('journal.thought_hint')),
                ),
                if (_remindAt case final date?)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _ReminderChip(
                      label: _reminderLabel(context, date),
                      onClear: () => setState(() => _remindAt = null),
                    ),
                  ),
                _NoteSwatches(
                  selected: _color,
                  onSelected: (index) => setState(() => _color = index),
                ),
                Row(
                  children: [
                    Expanded(
                      child: DesignButton(
                        context.tr('journal.save_note'),
                        color: Colors.white,
                        onPressed: _save,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: context.tr('journal.voice_note'),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black38,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _dictate,
                      icon: const Icon(TmsIcons.microphone),
                    ),
                    IconButton.filledTonal(
                      tooltip: context.tr('journal.remind_me'),
                      style: IconButton.styleFrom(
                        backgroundColor: _remindAt == null
                            ? Colors.black38
                            : Colors.white,
                        foregroundColor: _remindAt == null
                            ? Colors.white
                            : DesignColor.ink,
                      ),
                      onPressed: _pickReminder,
                      icon: const Icon(TmsIcons.alarm),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _NoteSwatches extends StatelessWidget {
  const _NoteSwatches({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black38,
      border: Border.all(color: Colors.white24),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: [
          for (final (index, color) in _notePalette.indexed)
            Semantics(
              selected: selected == index,
              child: IconButton(
                tooltip: context.tr(
                  'journal.note_colour',
                  namedArgs: {'number': '${index + 1}'},
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                onPressed: () => onSelected(index),
                icon: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected == index ? Colors.white : Colors.white38,
                      width: selected == index ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: selected == index
                      ? const Icon(
                          TmsIcons.check,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _ReminderChip extends StatelessWidget {
  const _ReminderChip({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 10, 5),
    decoration: BoxDecoration(
      color: Colors.black38,
      border: Border.all(color: Colors.white24),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        const Icon(TmsIcons.clock, size: 14, color: Colors.white),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Tooltip(
          message: context.tr('journal.clear_reminder'),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 30, height: 30),
          child: InkWell(
            onTap: onClear,
            child: const Icon(TmsIcons.close, size: 14, color: Colors.white70),
          ),
        ),
      ],
    ),
  );
}
