part of '../task_detail_screen.dart';

/// The Comments tab: the thread to read in place. Writing happens in the
/// sheet behind the bottom bar's Comments button.
class _CommentsList extends ConsumerWidget {
  const _CommentsList(this.task);
  final TaskItem task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = taskCommentsProvider(task);
    return _tabState(
      context,
      ref,
      ref.watch(provider),
      provider,
      empty: DesignEmpty(
        context.tr('tasks.empty.comments_title'),
        context.tr(
          task.permissions.canComment
              ? 'tasks.empty.comments_tab_body'
              : 'tasks.empty.comments_read_only',
        ),
        icon: TmsIcons.comment,
      ),
      (rows) => Column(
        spacing: 10,
        children: [for (final c in rows) _CommentBubble(c)],
      ),
    );
  }
}

class _CommentBubble extends StatelessWidget {
  const _CommentBubble(this.comment);
  final TaskComment comment;

  @override
  Widget build(BuildContext context) {
    final c = comment;
    if (c.mine) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .78,
          ),
          child: DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                Text(c.body, style: const TextStyle(fontSize: 13.5)),
                Text(
                  _when(context, c.at),
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final face = kitPerson(c.author.name);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: face.$2,
          child: Text(
            face.$1,
            style: const TextStyle(fontSize: 10, color: DesignColor.ink),
          ),
        ),
        Expanded(
          child: DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  '${c.author.firstName} · ${_when(context, c.at)}',
                  style: TextStyle(fontSize: 11, color: context.muted),
                ),
                Text(c.body, style: const TextStyle(fontSize: 13.5)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
