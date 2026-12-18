import '../../../../shared/widgets/tms_dropdown_field.dart';
import 'project_evidence.dart';
import 'project_form.dart';
import 'project_people_fields.dart';
import 'project_task_actions.dart';
import 'project_ui.dart';

/// One deliverable: who owns and confirms it, its evidence, and sending it
/// for review, accepting it or returning it.
Future<void> showDeliverable(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  String deliverableId,
) => showProjectSheet<void>(
  context,
  builder: (_) => _DeliverablePanel(
    page: context,
    pageRef: ref,
    projectId: projectId,
    deliverableId: deliverableId,
  ),
);

class _DeliverablePanel extends ConsumerStatefulWidget {
  const _DeliverablePanel({
    required this.page,
    required this.pageRef,
    required this.projectId,
    required this.deliverableId,
  });

  /// The page under the sheet, for what is said after it closes.
  final BuildContext page;
  final WidgetRef pageRef;
  final String projectId, deliverableId;

  @override
  ConsumerState<_DeliverablePanel> createState() => _DeliverablePanelState();
}

class _DeliverablePanelState extends ConsumerState<_DeliverablePanel> {
  DeliverableAction? _busy;

  Future<bool> _act(DeliverableAction action) async {
    if (_busy != null) return false;
    setState(() => _busy = action);
    final done = await runProject(
      context,
      () => ref
          .read(projectDetailProvider(widget.projectId).notifier)
          .act(widget.deliverableId, action),
    );
    if (mounted) setState(() => _busy = null);
    return done;
  }

  Future<void> _submit(ProjectDetail p, Deliverable d) async {
    final text = context.tr(
      'project.ds.submitted',
      namedArgs: {'name': p.confirmersOf(d).map(p.nameOf).join(', ')},
    );
    if (await _act(DeliverableAction.submit) && mounted) {
      designToast(context, text);
    }
  }

  Future<void> _accept(ProjectDetail p, Deliverable d) async {
    final asked = p.confirmersOf(d);
    final others = [
      for (final id in p.stillToConfirm(d))
        if (id != p.me) id,
    ];
    final last =
        !p.plan.needsEveryone ||
        asked.length < 2 ||
        !asked.contains(p.me) ||
        others.isEmpty;
    final text = last
        ? context.tr(
            'project.ds.accepted',
            namedArgs: {'name': d.name, 'v': '${d.version}'},
          )
        : context.tr(
            'project.ds.partly',
            namedArgs: {'name': others.map(p.nameOf).join(', ')},
          );
    if (!await _act(DeliverableAction.accept) || !mounted) return;
    Navigator.pop(context);
    if (widget.page.mounted) designToast(widget.page, text);
  }

  Future<void> _return(Deliverable d) async {
    final text = context.tr('project.ds.returned');
    final returned = await showProjectForm(
      context,
      title: context.tr('project.ds.return_title'),
      hint: context.tr('project.ds.return_hint'),
      fields: [
        FormFieldSpec.text(
          'reason',
          context.tr('project.f.reason'),
          required: true,
        ),
      ],
      button: context.tr('project.ds.return'),
      save: (v) async {
        await ref
            .read(projectDetailProvider(widget.projectId).notifier)
            .act(d.id, DeliverableAction.giveBack, reason: v.text('reason'));
        return null;
      },
    );
    if (returned && mounted) designToast(context, text);
  }

  void _confirmers(ProjectDetail p, Deliverable d, List<String> people) {
    if (people.isEmpty) {
      designToast(context, context.tr('project.cf.keep_one'));
      return;
    }
    saveProject(context, ref, p.id, (e) => e.setReviewers(d.id, people));
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(projectDetailProvider(widget.projectId)).value;
    final d = p?.plan.deliverable(widget.deliverableId);
    if (p == null || d == null) return const SizedBox(height: 200);
    final plan = p.plan;
    final state = plan.shownState(d);
    final manage = p.can.manage && !plan.closed;
    final tasks = plan.tasksOf(d.id);
    final open = tasks.where((t) => t.state != PlanTaskState.done).length;
    final asked = p.confirmersOf(d);
    final everyone = plan.needsEveryone && asked.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Row(
          spacing: 10,
          children: [
            Flexible(
              child: StateChip(
                deliverableStateName(context, state),
                deliverableColor(context, state),
              ),
            ),
            Text(
              context.tr(
                'project.ds.version',
                namedArgs: {'v': '${d.version}'},
              ),
              style: TextStyle(color: context.muted, fontSize: 13),
            ),
          ],
        ),
        Text(
          d.name,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        if (manage)
          TmsDropdownField<String>(
            label: context.tr('project.owner'),
            value: d.owner.isEmpty ? null : d.owner,
            options: [for (final (id, _) in personChoices(p, d.owner)) id],
            format: p.nameOf,
            onChanged: (to) {
              if (to == d.owner) return;
              saveProject(
                context,
                ref,
                p.id,
                (e) => e.giveDeliverable(d.id, to),
                done: context.tr('project.saved'),
              );
            },
          )
        else
          ProjectFact(context.tr('project.owner'), p.nameOf(d.owner)),
        ProjectCard(
          spacing: DesignSpace.item,
          children: [
            if (d.accepted)
              ProjectFact(
                context.tr('project.ts.accepted_by'),
                [
                  p.nameOf(d.acceptedBy),
                  projectDay(context, d.acceptedAt),
                  'v${d.acceptedVersion}',
                ].join(' · '),
              ),
            ProjectFact(
              context.tr('project.ds.due'),
              projectDay(context, d.due),
            ),
            ProjectFact(
              context.tr('project.ds.tasks'),
              context.tr(
                'project.ds.tasks_done',
                namedArgs: {
                  'a': '${tasks.length - open}',
                  'b': '${tasks.length}',
                },
              ),
            ),
            if (d.accept.isNotEmpty)
              ProjectFact(context.tr('project.ds.accepted_when'), d.accept),
          ],
        ),
        if (!d.accepted)
          TmsFormSection(
            label: context.tr('project.cf.title'),
            helper: !everyone
                ? null
                : state == DeliverableState.submitted
                ? context.plural(
                    'project.cf.progress',
                    asked.length,
                    namedArgs: {
                      'done':
                          '${asked.where((x) => plan.hasConfirmed(d, x)).length}',
                    },
                  )
                : context.plural('project.cf.all_hint', asked.length),
            child: manage
                ? PeopleToggle(
                    people: [
                      for (final id in {...asked, ...p.team})
                        if (id != d.owner || asked.contains(id)) id,
                    ],
                    selected: asked,
                    nameOf: p.nameOf,
                    photoOf: p.photoOf,
                    onChanged: (people) => _confirmers(p, d, people),
                  )
                : Text(asked.map(p.nameOf).join(', ')),
          ),
        EvidenceBlock(p, d),
        if (d.returnReason.isNotEmpty)
          ProjectNote(
            d.returnReason,
            title: context.tr('project.del.returned'),
            color: DesignColor.red,
            icon: TmsIcons.undo,
          ),
        if (state == DeliverableState.changed)
          ProjectNote(
            context.tr(
              'project.ds.changed_note',
              namedArgs: {
                'a': '${d.acceptedVersion ?? 0}',
                'b': '${d.version}',
              },
            ),
          ),
        if (!plan.closed) ..._review(p, d, state, open: open),
        TmsFormSection(
          label: context.tr('project.ts.history'),
          child: ProjectHistory(
            d.history,
            empty: context.tr('project.ds.no_decisions'),
          ),
        ),
      ],
    );
  }

  List<Widget> _review(
    ProjectDetail p,
    Deliverable d,
    DeliverableState state, {
    required int open,
  }) {
    final left = p.stillToConfirm(d).map(p.nameOf).join(', ');
    return switch (state) {
      DeliverableState.submitted when p.mayReview(d) => [
        if (!p.confirmersOf(d).contains(p.me))
          DesignLabel(
            context.tr('project.ds.stand_in', namedArgs: {'name': left}),
          ),
        DesignButton(
          context.tr('project.ds.accept', namedArgs: {'v': '${d.version}'}),
          icon: TmsIcons.check,
          busy: _busy == DeliverableAction.accept,
          onPressed: () => _accept(p, d),
        ),
        DesignButton(
          context.tr('project.ds.return'),
          icon: TmsIcons.undo,
          secondary: true,
          onPressed: _busy == null ? () => _return(d) : null,
        ),
      ],
      DeliverableState.submitted => [
        DesignLabel(
          d.owner == p.me && p.can.manage
              ? context.tr('project.ds.self_review')
              : context.tr('project.ds.waiting', namedArgs: {'name': left}),
        ),
      ],
      DeliverableState.accepted when p.can.manage => [
        DesignButton(
          context.tr('project.ds.material_edit'),
          icon: TmsIcons.edit,
          secondary: true,
          onPressed: () =>
              saveProject(context, ref, p.id, (e) => e.materialEdit(d.id)),
        ),
      ],
      DeliverableState.accepted ||
      DeliverableState.cancelled ||
      DeliverableState.notRecorded => const [],
      _ when open > 0 => [
        DesignLabel(context.plural('project.ds.finish_first', open)),
      ],
      _ when p.maySubmit(d) => [
        DesignButton(
          context.tr(submitLabel(state)),
          icon: TmsIcons.send,
          busy: _busy == DeliverableAction.submit,
          onPressed: () => _submit(p, d),
        ),
      ],
      _ => const [],
    };
  }
}

/// What sending a deliverable is called, the first time or again.
String submitLabel(DeliverableState state) =>
    state == DeliverableState.returned || state == DeliverableState.changed
    ? 'project.resubmit'
    : 'project.submit_for_review';
