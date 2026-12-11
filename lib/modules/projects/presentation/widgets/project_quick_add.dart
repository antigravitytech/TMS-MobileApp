part of '../project_detail_screen.dart';

/// "Add a task" at the top of Work: a title, the deliverable it serves and
/// who does it. Shown to whoever may add work, as on the web.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd({required this.project, this.focus});
  final ProjectDetail project;

  /// Focused when the page's "Add task" action is picked.
  final FocusNode? focus;
  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final _title = TextEditingController();
  String? _deliverable, _owner;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _add(String? deliverable, String owner) async {
    final title = _title.text.trim();
    if (title.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(projectDetailProvider(widget.project.id).notifier)
          .addTask(title: title, deliverable: deliverable, owner: owner);
      if (!mounted) return;
      _title.clear();
      designToast(
        context,
        context.tr('project.quick_add.added', namedArgs: {'name': title}),
      );
    } catch (error) {
      if (mounted) projectError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final addable = p.addableFor(p.me);
    // A manager can add work before there's a deliverable: the first task
    // makes one named after the project.
    final make = p.needsDeliverableFor(p.me);
    if (p.closed || (addable.isEmpty && !make)) return const SizedBox.shrink();
    final deliverable =
        addable.where((d) => d.id == _deliverable).firstOrNull ??
        addable.firstOrNull;
    final owner = p.people.containsKey(_owner) ? _owner! : p.me;
    String person(String id) =>
        id == p.me ? context.tr('project.you') : p.nameOf(id).split(' ').first;
    Widget picker(String label, List<Widget> chips) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
        TmsChipRow(padding: 0, children: chips),
      ],
    );
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          Row(
            spacing: DesignSpace.label,
            children: [
              Expanded(
                child: TmsTextField(
                  label: context.tr('project.quick_add.hint'),
                  hideLabel: true,
                  hint: context.tr('project.quick_add.hint'),
                  controller: _title,
                  focusNode: widget.focus,
                  enabled: !_busy,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _add(deliverable?.id, owner),
                ),
              ),
              _busy
                  ? const SizedBox.square(
                      dimension: 44,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : KitIconButton(
                      icon: TmsIcons.add,
                      primary: _title.text.trim().isNotEmpty,
                      tooltip: context.tr('project.add_task'),
                      onPressed: () => _add(deliverable?.id, owner),
                    ),
            ],
          ),
          if (addable.length > 1)
            picker(context.tr('project.quick_add.deliverable'), [
              for (final d in addable)
                TmsChip(
                  label: d.name,
                  compact: true,
                  selected: d.id == deliverable?.id,
                  onTap: () => setState(() => _deliverable = d.id),
                ),
            ]),
          if (p.people.length > 1)
            picker(context.tr('project.quick_add.owner'), [
              for (final id in p.people.keys)
                TmsChip(
                  label: person(id),
                  compact: true,
                  selected: id == owner,
                  leading: DesignAvatar(
                    kitPerson(p.nameOf(id)).$1,
                    color: kitPerson(p.nameOf(id)).$2,
                    size: 20,
                  ),
                  onTap: () => setState(() => _owner = id),
                ),
            ]),
          if (addable.length <= 1)
            DesignLabel(
              context.tr(
                'project.quick_add.under',
                namedArgs: {'name': deliverable?.name ?? p.name},
              ),
            ),
        ],
      ),
    );
  }
}
