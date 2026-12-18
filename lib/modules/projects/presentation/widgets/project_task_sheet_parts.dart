part of 'project_task_sheet.dart';

String _plain(double n) =>
    n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1);

/// A task this one waits for.
class _WaitRow extends StatelessWidget {
  const _WaitRow({
    required this.task,
    required this.onOpen,
    required this.onUnlink,
  });
  final PlanTask task;
  final VoidCallback onOpen;
  final VoidCallback? onUnlink;

  @override
  Widget build(BuildContext context) {
    final done = task.state == PlanTaskState.done;
    return ListTile(
      leading: Icon(
        done ? TmsIcons.checkCircle : TmsIcons.timer,
        size: 20,
        color: done ? DesignColor.green : DesignColor.amber,
      ),
      title: Text(task.title, style: const TextStyle(fontSize: 14.5)),
      subtitle: DesignLabel(taskStateName(context, task.state)),
      trailing: onUnlink == null
          ? null
          : IconButton(
              tooltip: context.tr('project.ts.unlink'),
              icon: const Icon(TmsIcons.close, size: 18),
              onPressed: onUnlink,
            ),
      onTap: onOpen,
    );
  }
}

/// A box with a button beside it that adds what was typed.
class _AddLine extends StatefulWidget {
  const _AddLine({
    required this.hint,
    required this.icon,
    required this.action,
    required this.onAdd,
  });
  final String hint, action;
  final IconData icon;

  /// False when it wasn't saved, so the words stay.
  final Future<bool> Function(String text) onAdd;

  @override
  State<_AddLine> createState() => _AddLineState();
}

class _AddLineState extends State<_AddLine> {
  final _text = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final added = await widget.onAdd(text);
    if (!mounted) return;
    if (added) _text.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: TmsTextField(
          label: widget.hint,
          hint: widget.hint,
          hideLabel: true,
          controller: _text,
          fillColor: context.background,
          enabled: !_busy,
          onSubmitted: (_) => _add(),
        ),
      ),
      KitIconButton(
        icon: widget.icon,
        tooltip: widget.action,
        primary: true,
        onPressed: _add,
      ),
    ],
  );
}

class _Checklist extends ConsumerWidget {
  const _Checklist({required this.project, required this.task});
  final ProjectDetail project;
  final PlanTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final may = project.mayMove(task);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        if (task.checklist.isEmpty)
          DesignLabel(context.tr('project.ts.no_checklist'))
        else
          DesignSection(
            children: [
              for (final (i, item) in task.checklist.indexed)
                CheckboxListTile(
                  value: item.done,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: !may
                      ? null
                      : (on) => saveProject(
                          context,
                          ref,
                          project.id,
                          (e) => e.tickChecklist(task.id, i, on ?? false),
                        ),
                  title: Text(
                    item.text,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: item.done ? context.muted : null,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
            ],
          ),
        if (may)
          _AddLine(
            hint: context.tr('project.ts.add_item'),
            icon: TmsIcons.add,
            action: context.tr('project.add'),
            onAdd: (text) => saveProject(
              context,
              ref,
              project.id,
              (e) => e.addChecklistItem(task.id, text),
            ),
          ),
      ],
    );
  }
}

class _Discussion extends ConsumerWidget {
  const _Discussion({required this.project, required this.task});
  final ProjectDetail project;
  final PlanTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      if (task.comments.isEmpty)
        DesignLabel(context.tr('project.ts.no_comments')),
      for (final c in task.comments)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            PersonFace(
              project.nameOf(c.who),
              size: 32,
              photo: project.photoOf(c.who),
            ),
            Expanded(
              child: ProjectFact(
                '${project.firstName(c.who)} · '
                '${projectShortDay(context, parseDay(c.at))}',
                c.text,
              ),
            ),
          ],
        ),
      if (project.mayMove(task))
        _AddLine(
          hint: context.tr('project.ts.write_comment'),
          icon: TmsIcons.send,
          action: context.tr('project.ts.send_comment'),
          onAdd: (text) => saveProject(
            context,
            ref,
            project.id,
            (e) => e.comment(task.id, text),
          ),
        ),
    ],
  );
}

/// What happened, newest first.
class _History extends StatelessWidget {
  const _History(this.notes, this.empty);
  final List<PlanNote> notes;
  final String empty;

  @override
  Widget build(BuildContext context) =>
      ProjectHistory(notes, empty: context.tr(empty));
}
