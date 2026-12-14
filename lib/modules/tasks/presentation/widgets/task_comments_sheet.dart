part of '../task_detail_screen.dart';

/// The bottom bar's Comments button, with how many there are.
class _CommentsButton extends ConsumerWidget {
  const _CommentsButton({required this.task, required this.draft});
  final TaskItem task;

  /// The unsent comment, kept by the screen so closing the sheet keeps it.
  final TextEditingController draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(taskCommentsProvider(task)).value?.length ?? 0;
    final label = context.tr('tasks.comments');
    return SizedBox(
      width: 52,
      height: 52,
      child: Badge(
        isLabelVisible: count > 0,
        backgroundColor: DesignColor.purple,
        textColor: DesignColor.ink,
        offset: const Offset(-2, 2),
        label: Text(
          NumberFormat.compact(locale: context.locale.toString()).format(count),
        ),
        child: DesignIcon(
          icon: TmsIcons.comment,
          label: label,
          onPressed: () => _showComments(context, task, draft),
        ),
      ),
    );
  }
}

Future<void> _showComments(
  BuildContext context,
  TaskItem task,
  TextEditingController draft,
) => showTmsBottomSheet<void>(
  context: context,
  expand: true,
  showDragHandle: true,
  radius: 30,
  builder: (_) => _CommentsSheet(task: task, draft: draft),
);

/// The thread fills the sheet and scrolls on its own; the composer stays
/// pinned above the keyboard, however many comments there are.
class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.task, required this.draft});
  final TaskItem task;
  final TextEditingController draft;
  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _scroll = ScrollController();
  bool _sending = false;

  /// People picked from the `@` list, so the comment can tag them.
  final _picked = <TaskPerson>[];

  @override
  void initState() {
    super.initState();
    _toLatest();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Shows the newest comment once the list has laid out.
  void _toLatest({bool animate = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        animate
            ? _scroll.animateTo(
                end,
                duration: DesignMotion.duration(context, DesignMotion.fast),
                curve: DesignMotion.curve,
              )
            : _scroll.jumpTo(end);
      });

  Future<void> _send() async {
    final text = widget.draft.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(taskCommentsProvider(widget.task).notifier)
          .add(text, mentions: mentionedIds(text, _picked));
      widget.draft.clear();
      _picked.clear();
      _toLatest(animate: true);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = taskCommentsProvider(widget.task);
    final comments = ref.watch(provider);
    ref.listen(provider, (previous, next) {
      if (previous?.value == null && next.value != null) _toLatest();
    });
    final count = comments.value?.length ?? 0;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignSpace.page,
                0,
                DesignSpace.page,
                DesignSpace.item,
              ),
              child: Row(
                spacing: DesignSpace.label,
                children: [
                  Text(
                    context.tr('tasks.comments'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (count > 0)
                    Text(
                      NumberFormat.decimalPattern(
                        context.locale.toString(),
                      ).format(count),
                      style: TextStyle(fontSize: 15, color: context.muted),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: context.outline),
            Expanded(
              child: ListView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(DesignSpace.page),
                children: [
                  _tabState(
                    context,
                    ref,
                    comments,
                    provider,
                    empty: DesignEmpty(
                      context.tr('tasks.empty.comments_title'),
                      context.tr(
                        widget.task.permissions.canComment
                            ? 'tasks.empty.comments_body'
                            : 'tasks.empty.comments_read_only',
                      ),
                      icon: TmsIcons.comment,
                    ),
                    (rows) => Column(
                      spacing: 10,
                      children: [
                        for (final c in rows)
                          _CommentBubble(c, task: widget.task),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.task.permissions.canComment)
              ListenableBuilder(
                listenable: widget.draft,
                builder: (context, _) {
                  final at = mentionAt(widget.draft.value);
                  if (at == null) return const SizedBox.shrink();
                  return _MentionPanel(
                    query: at.query,
                    onPick: (person) {
                      widget.draft.value = insertMention(
                        widget.draft.value,
                        at,
                        person,
                      );
                      _picked.add(person);
                    },
                  );
                },
              ),
            if (widget.task.permissions.canComment)
              _Composer(
                controller: widget.draft,
                sending: _sending,
                onSend: _send,
              ),
          ],
        ),
      ),
    );
  }
}

/// The inline composer pinned to the sheet's bottom edge.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.panel,
      border: Border(top: BorderSide(color: context.outline)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 10,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: context.tr('tasks.comment_hint'),
                  hintMaxLines: 1,
                  hintStyle: TextStyle(color: context.muted),
                  isDense: true,
                  filled: true,
                  fillColor: context.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(color: context.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(color: context.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: DesignColor.purple),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => IconButton.filled(
                onPressed: sending || controller.text.trim().isEmpty
                    ? null
                    : onSend,
                icon: sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(TmsIcons.send),
                tooltip: context.tr('tasks.send_comment'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
