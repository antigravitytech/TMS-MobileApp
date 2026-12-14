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
        children: [for (final c in rows) _CommentBubble(c, task: task)],
      ),
    );
  }
}

class _CommentBubble extends ConsumerWidget {
  const _CommentBubble(this.comment, {required this.task});
  final TaskComment comment;
  final TaskItem task;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action, [
    String? done,
  ]) async {
    try {
      await action();
      if (done != null && context.mounted) designToast(context, done);
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('tasks.comment_delete_title'),
      message: comment.body,
      confirmLabel: context.tr('tasks.comment_delete'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    await _run(
      context,
      () => ref.read(taskCommentsProvider(task).notifier).remove(comment),
      context.tr('tasks.comment_deleted'),
    );
  }

  /// Like with its count, and delete for the author or an editor.
  Widget _actions(BuildContext context, WidgetRef ref) {
    final c = comment;
    final canDelete = c.mine || task.permissions.canEdit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        TmsIconAction(
          icon: TmsIcons.heart,
          size: 28,
          iconSize: 15,
          color: c.liked ? DesignColor.rose : context.muted,
          tooltip: context.tr(
            c.liked ? 'tasks.comment_unlike' : 'tasks.comment_like',
          ),
          onTap: () => _run(
            context,
            () => ref
                .read(taskCommentsProvider(task).notifier)
                .toggleLike(comment),
          ),
        ),
        if (c.likes > 0)
          Text(
            '${c.likes}',
            style: TextStyle(fontSize: 11, color: context.muted),
          ),
        if (canDelete) ...[
          const SizedBox(width: 6),
          TmsIconAction(
            icon: TmsIcons.delete,
            size: 28,
            iconSize: 15,
            tooltip: context.tr('tasks.comment_delete'),
            onTap: () => _delete(context, ref),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = comment;
    final actions = c.id.isEmpty ? null : _actions(context, ref);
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    ?actions,
                    Text(
                      _when(context, c.at),
                      style: TextStyle(fontSize: 11, color: context.muted),
                    ),
                  ],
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
                ?actions,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
