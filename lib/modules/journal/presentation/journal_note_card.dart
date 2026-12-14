part of 'journal_screen.dart';

String _reminderLabel(BuildContext context, DateTime at) {
  final locale = context.locale.toString();
  final now = DateTime.now();
  final time = DateFormat.jm(locale).format(at);
  if (DateUtils.isSameDay(at, now)) {
    return context.tr('journal.today_at', namedArgs: {'time': time});
  }
  return '${DateFormat.MMMd(locale).format(at)}, $time';
}

String _editedLabel(BuildContext context, DateTime at) {
  final age = DateTime.now().difference(at);
  if (age.inMinutes < 1) return context.tr('journal.edited_just_now');
  final ago = age.inHours < 1
      ? context.tr('journal.minutes_ago', namedArgs: {'n': '${age.inMinutes}'})
      : age.inDays < 1
      ? context.tr('journal.hours_ago', namedArgs: {'n': '${age.inHours}'})
      : age.inDays < 7
      ? context.tr('journal.days_ago', namedArgs: {'n': '${age.inDays}'})
      : DateFormat.MMMd(context.locale.toString()).format(at);
  return context.tr('journal.edited', namedArgs: {'time': ago});
}

/// Two masonry columns; each note goes to the shorter column so far.
class _NoteColumns extends StatelessWidget {
  const _NoteColumns({
    required this.notes,
    required this.onOpen,
    required this.onPin,
    required this.onMore,
    this.shelved = false,
  });

  final List<JournalNote> notes;
  final ValueChanged<JournalNote> onOpen, onPin, onMore;

  /// Archived and trashed notes can't be pinned.
  final bool shelved;

  static double _estimate(JournalNote note) =>
      70 +
      note.title.length * .9 +
      note.body.length * 1.1 +
      '\n'.allMatches(note.body).length * 20 +
      (note.remindAt == null ? 0 : 36);

  @override
  Widget build(BuildContext context) {
    final columns = [<JournalNote>[], <JournalNote>[]];
    final heights = [0.0, 0.0];
    for (final note in notes) {
      final i = heights[0] <= heights[1] ? 0 : 1;
      columns[i].add(note);
      heights[i] += _estimate(note);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        for (final column in columns)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                for (final note in column)
                  _NoteCard(
                    key: ValueKey(note.id),
                    note: note,
                    onOpen: () => onOpen(note),
                    onPin: shelved ? null : () => onPin(note),
                    onMore: () => onMore(note),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    super.key,
    required this.note,
    required this.onOpen,
    required this.onPin,
    required this.onMore,
  });

  final JournalNote note;
  final VoidCallback onOpen, onMore;
  final VoidCallback? onPin;

  @override
  Widget build(BuildContext context) {
    final color = _paletteIndex(note.color);
    final radius = BorderRadius.circular(20);
    return Material(
      color: _notePalette[color],
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onMore,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: _noteEdges[color], width: 3)),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 56),
                      child: Text(
                        note.title,
                        style: const TextStyle(
                          color: Color(0xfff3f5fe),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (note.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        note.body,
                        maxLines: 10,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xcce9e9ed),
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (note.remindAt case final at?) ...[
                      const SizedBox(height: 10),
                      _ReminderTag(_reminderLabel(context, at)),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      _editedLabel(context, note.updatedAt),
                      style: const TextStyle(
                        color: Color(0x80e9e9ed),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Row(
                  children: [
                    if (onPin case final pin?) _PinButton(note, pin),
                    _NoteMore(onMore),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinButton extends StatelessWidget {
  const _PinButton(this.note, this.onPin);

  final JournalNote note;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: note.pinned,
    child: IconButton(
      tooltip: context.tr(note.pinned ? 'journal.unpin' : 'journal.pin'),
      onPressed: onPin,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      style: IconButton.styleFrom(
        backgroundColor: note.pinned
            ? Colors.white.withValues(alpha: .16)
            : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: AnimatedSwitcher(
        duration: DesignMotion.duration(context, DesignMotion.fast),
        child: Icon(
          note.pinned ? TmsIcons.pinned : TmsIcons.pin,
          key: ValueKey(note.pinned),
          size: 15,
          color: note.pinned ? Colors.white : const Color(0x99e9e9ed),
        ),
      ),
    ),
  );
}

class _ReminderTag extends StatelessWidget {
  const _ReminderTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .2),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        const Icon(TmsIcons.alarm, size: 12, color: Color(0xfff3f5fe)),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xfff3f5fe),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
