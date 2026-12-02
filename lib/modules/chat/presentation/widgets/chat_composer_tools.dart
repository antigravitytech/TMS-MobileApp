part of '../conversation_screen.dart';

enum _ComposerAction { attach, task, mention, createTask, poll, meeting }

/// The composer's "+" menu, grouped like the web composer.
Future<_ComposerAction?> _showComposerMenu(BuildContext context) {
  Widget item(
    BuildContext sheet,
    _ComposerAction action,
    IconData icon,
    String label,
  ) => DesignTile(
    title: sheet.tr(label),
    icon: icon,
    onTap: () => Navigator.pop(sheet, action),
  );
  return designSheet<_ComposerAction>(
    context,
    title: '',
    builder: (sheet) => Column(
      children: [
        item(
          sheet,
          _ComposerAction.attach,
          TmsIcons.attachment,
          'chat.attach_files',
        ),
        item(sheet, _ComposerAction.task, TmsIcons.hashtag, 'chat.link_a_task'),
        item(
          sheet,
          _ComposerAction.mention,
          TmsIcons.mention,
          'chat.mention_someone',
        ),
        Divider(height: 16, color: sheet.outline),
        item(
          sheet,
          _ComposerAction.createTask,
          TmsIcons.taskAdd,
          'chat.create_a_task',
        ),
        item(
          sheet,
          _ComposerAction.meeting,
          TmsIcons.calendar,
          'calendar.book.title',
        ),
        item(sheet, _ComposerAction.poll, TmsIcons.poll, 'chat.new_poll'),
      ],
    ),
  );
}

/// The `@` or `#` being typed just before the cursor, with what follows it.
({String trigger, String query, int start})? _composerTrigger(
  TextEditingValue value,
) {
  final cursor = value.selection.baseOffset;
  if (cursor < 0 || cursor > value.text.length) return null;
  final match = RegExp(
    r'(^|\s)([@#])([^\s@#]{0,30})$',
  ).firstMatch(value.text.substring(0, cursor));
  if (match == null) return null;
  return (
    trigger: match[2]!,
    query: match[3]!,
    start: match.start + match[1]!.length,
  );
}

/// People for `@`, tasks for `#`, in a card above the composer.
class _SuggestionPanel extends ConsumerWidget {
  const _SuggestionPanel({
    required this.trigger,
    required this.query,
    required this.onPerson,
    required this.onTask,
  });
  final String trigger, query;
  final ValueChanged<ChatMember> onPerson;
  final ValueChanged<ChatTaskBrief> onTask;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = trigger == '@';
    final rows = people
        ? ref
              .watch(chatMentionSuggestionsProvider(query))
              .whenData(
                (list) => [
                  for (final p in list)
                    _SuggestionRow(
                      leading: DesignAvatar(
                        kitPerson(p.name).$1,
                        size: 30,
                        color: context.raised,
                      ),
                      title: p.name,
                      trailing: p.title,
                      onTap: () => onPerson(p),
                    ),
                ],
              )
        : ref
              .watch(chatTaskSuggestionsProvider(query))
              .whenData(
                (list) => [
                  for (final t in list)
                    _SuggestionRow(
                      leading: _TaskReference(t),
                      title: t.title,
                      onTap: () => onTask(t),
                    ),
                ],
              );
    final items = rows.value;
    if (items != null && items.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.outline),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text(
              context.tr(people ? 'chat.people' : 'chat.tasks').toUpperCase(),
              style: TextStyle(
                color: context.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
          if (items == null)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                children: items,
              ),
            ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.leading,
    required this.title,
    required this.onTap,
    this.trailing = '',
  });
  final Widget leading;
  final String title, trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          leading,
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (trailing.isNotEmpty)
            Flexible(
              child: Text(
                trailing,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.muted, fontSize: 12),
              ),
            ),
        ],
      ),
    ),
  );
}

/// `● TK-5` with a dot coloured by the task's status.
class _TaskReference extends StatelessWidget {
  const _TaskReference(this.task);
  final ChatTaskBrief task;

  static Color statusColor(String status) => switch (status) {
    'completed' || 'approved' => DesignColor.green,
    'in_progress' || 'submitted' => DesignColor.blue,
    'returned' || 'overdue' => DesignColor.red,
    _ => DesignColor.amber,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: context.raised,
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: statusColor(task.status),
            shape: BoxShape.circle,
          ),
        ),
        Text(
          task.reference,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Files waiting to be sent, each removable.
class _DraftAttachments extends StatelessWidget {
  const _DraftAttachments({required this.files, required this.onRemove});
  final List<PickedFile> files;
  final ValueChanged<PickedFile> onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      children: [
        for (final file in files)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InputChip(
              avatar: Icon(
                chatAttachmentKind(file.name) == 'image'
                    ? TmsIcons.image
                    : TmsIcons.file,
                size: 16,
              ),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(file.name, overflow: TextOverflow.ellipsis),
              ),
              deleteIcon: const Icon(TmsIcons.close, size: 14),
              deleteButtonTooltipMessage: context.tr('chat.remove_file'),
              onDeleted: () => onRemove(file),
              backgroundColor: context.panel,
              side: BorderSide(color: context.outline),
            ),
          ),
      ],
    ),
  );
}
