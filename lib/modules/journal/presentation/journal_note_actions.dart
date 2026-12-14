part of 'journal_screen.dart';

/// What the note menu can do, by shelf, as the web's note card offers.
enum _NoteAction {
  snooze15,
  snooze60,
  snoozeDay,
  archive,
  trash,
  restore,
  delete,
}

extension on _JournalScreenState {
  /// The note menu: snooze a reminder that has rung, archive or trash a
  /// note, and restore or delete one from the archive or the trash.
  Future<void> _actions(JournalNote note) async {
    final shelf = _shelf;
    final rang =
        shelf == JournalShelf.active &&
        (note.remindAt?.isBefore(DateTime.now()) ?? false);
    final actions = [
      if (rang) ...[
        _NoteAction.snooze15,
        _NoteAction.snooze60,
        _NoteAction.snoozeDay,
      ],
      if (shelf == JournalShelf.active) _NoteAction.archive,
      if (shelf != JournalShelf.active) _NoteAction.restore,
      if (shelf != JournalShelf.trashed) _NoteAction.trash,
      if (shelf == JournalShelf.trashed) _NoteAction.delete,
    ];
    final picked = await designSheet<_NoteAction>(
      context,
      title: note.title.isEmpty ? context.tr('journal.untitled') : note.title,
      builder: (sheet) => DesignSection(
        children: [
          for (final a in actions)
            DesignTile(
              icon: switch (a) {
                _NoteAction.snooze15 ||
                _NoteAction.snooze60 ||
                _NoteAction.snoozeDay => TmsIcons.alarm,
                _NoteAction.archive => TmsIcons.folder,
                _NoteAction.restore => TmsIcons.undo,
                _NoteAction.trash || _NoteAction.delete => TmsIcons.delete,
              },
              color: a == _NoteAction.delete ? DesignColor.red : null,
              title: context.tr(switch (a) {
                _NoteAction.restore when shelf == JournalShelf.archived =>
                  'journal.actions.unarchive',
                _ => 'journal.actions.${a.name}',
              }),
              onTap: () => Navigator.pop(sheet, a),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    if (picked == _NoteAction.delete &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('journal.actions.delete_title'),
          message: context.tr('journal.actions.delete_body'),
          confirmLabel: context.tr('journal.actions.delete'),
          icon: TmsIcons.delete,
          destructive: true,
        )) {
      return;
    }
    if (!mounted) return;
    final notes = ref.read(journalProvider.notifier);
    try {
      await switch (picked) {
        _NoteAction.snooze15 => notes.snooze(note, 15),
        _NoteAction.snooze60 => notes.snooze(note, 60),
        _NoteAction.snoozeDay => notes.snooze(note, 60 * 24),
        _NoteAction.archive => notes.archive(note),
        _NoteAction.trash => notes.trash(note),
        _NoteAction.restore => notes.restore(note, shelf),
        _NoteAction.delete => notes.deleteForever(note),
      };
      if (!mounted) return;
      designToast(context, context.tr('journal.actions.done_${picked.name}'));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }
}

class _NoteMore extends StatelessWidget {
  const _NoteMore(this.onTap);
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.tr('journal.actions.menu'),
    onPressed: onTap,
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    icon: const Icon(TmsIcons.more, size: 15, color: Color(0x99e9e9ed)),
  );
}

/// The Trash tab's note on how long notes stay, and Empty trash.
class _TrashBar extends StatelessWidget {
  const _TrashBar({required this.empty, required this.onEmpty});
  final bool empty;
  final VoidCallback onEmpty;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      DesignLabel(context.tr('journal.trash_hint')),
      if (!empty)
        DesignButton(
          context.tr('journal.actions.empty_trash'),
          icon: TmsIcons.delete,
          secondary: true,
          onPressed: () async {
            if (await showTmsConfirmDialog(
              context,
              title: context.tr('journal.actions.empty_title'),
              message: context.tr('journal.actions.empty_body'),
              confirmLabel: context.tr('journal.actions.empty_trash'),
              icon: TmsIcons.delete,
              destructive: true,
            )) {
              onEmpty();
            }
          },
        ),
    ],
  );
}
