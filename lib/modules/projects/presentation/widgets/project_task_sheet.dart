import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_option_sheet.dart';
import 'project_deliverable_sheet.dart';
import 'project_evidence.dart';
import 'project_form.dart';
import 'project_task_actions.dart';
import 'project_ui.dart';

part 'project_task_details.dart';
part 'project_task_sheet_parts.dart';

enum _TaskTab { details, checklist, discussion, history }

/// One task of the plan: its dates, what it waits for, its checklist and
/// evidence, what people said and what happened.
Future<void> showPlanTask(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  String taskId,
) => showProjectSheet<void>(
  context,
  builder: (_) => _TaskPanel(
    page: context,
    pageRef: ref,
    projectId: projectId,
    taskId: taskId,
  ),
);

class _TaskPanel extends ConsumerStatefulWidget {
  const _TaskPanel({
    required this.page,
    required this.pageRef,
    required this.projectId,
    required this.taskId,
  });

  /// The page under the sheet, for what is said after it closes.
  final BuildContext page;
  final WidgetRef pageRef;
  final String projectId, taskId;

  @override
  ConsumerState<_TaskPanel> createState() => _TaskPanelState();
}

class _TaskPanelState extends ConsumerState<_TaskPanel> {
  var _tab = _TaskTab.details;

  /// The task shown; what it waits for opens in its place.
  late String _id = widget.taskId;

  Future<bool> _save(
    ProjectDetail p,
    void Function(PlanEditor e) change, {
    String? done,
  }) => saveProject(context, ref, p.id, change, done: done);

  /// Closes the sheet and does [next] on the page, where its message and
  /// Undo can be seen.
  void _leave(void Function(BuildContext page, WidgetRef ref) next) {
    Navigator.pop(context);
    if (widget.page.mounted) next(widget.page, widget.pageRef);
  }

  Future<void> _remove(PlanTask t) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('project.ts.remove_title'),
      message: context.tr(
        'project.ts.remove_body',
        namedArgs: {'name': t.title},
      ),
      confirmLabel: context.tr('project.ts.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !mounted) return;
    final done = context.tr('project.ts.removed');
    _leave(
      (page, ref) => saveProject(
        page,
        ref,
        widget.projectId,
        (e) => e.removeTask(t.id),
        done: done,
        undo: true,
      ),
    );
  }

  Future<void> _waitFor(ProjectDetail p, PlanTask t) async {
    final waits = {for (final d in t.deps) d.id};
    final before = await showTmsOptionSheet<String>(
      context,
      title: context.tr('project.ts.add_dep'),
      options: [
        for (final o in p.plan.tasks)
          if (o.id != t.id &&
              o.state != PlanTaskState.cancelled &&
              !waits.contains(o.id))
            (value: o.id, label: o.title),
      ],
      selected: '',
    );
    if (before == null || !mounted) return;
    if (cycleIfLinked(p.plan, t.id, before) != null) {
      designToast(context, context.tr('project.ts.loop'));
      return;
    }
    await _save(p, (e) => e.linkTask(t.id, before));
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(projectDetailProvider(widget.projectId)).value;
    final t = p?.plan.task(_id);
    if (p == null || t == null) return const SizedBox(height: 200);
    final mayEdit = p.mayEdit(t) && !p.plan.closed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Row(
          spacing: 10,
          children: [
            StateChip(
              taskStateName(context, t.state),
              taskStateColor(context, t.state),
            ),
            Expanded(
              child: Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
            ),
            if (mayEdit)
              DesignIcon(
                icon: TmsIcons.delete,
                label: context.tr('project.ts.remove'),
                onPressed: () => _remove(t),
              ),
          ],
        ),
        if (mayEdit)
          SavedField(
            key: ValueKey('title-$_id'),
            label: context.tr('project.ts.name'),
            value: t.title,
            maxLength: 200,
            onSave: (title) => _save(p, (e) => e.renameTask(t.id, title)),
          )
        else
          Text(
            t.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final tab in _TaskTab.values)
              TmsChip(
                label: context.tr('project.ts.${tab.name}'),
                selected: tab == _tab,
                onTap: () => setState(() => _tab = tab),
              ),
          ],
        ),
        ...switch (_tab) {
          _TaskTab.details => [
            _TaskDetails(
              key: ValueKey(_id),
              project: p,
              task: t,
              mayEdit: mayEdit,
              onSave: (change) => _save(p, change),
              onWaitFor: () => _waitFor(p, t),
              onOpen: (id) => setState(() {
                _id = id;
                _tab = _TaskTab.details;
              }),
              onLeave: _leave,
            ),
          ],
          _TaskTab.checklist => [
            _Checklist(project: p, task: t),
            if (p.plan.deliverable(t.deliverable) case final d?)
              EvidenceBlock(p, d),
          ],
          _TaskTab.discussion => [_Discussion(project: p, task: t)],
          _TaskTab.history => [_History(t.history, 'project.ts.no_history')],
        },
      ],
    );
  }
}
