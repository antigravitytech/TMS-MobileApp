import 'project_form.dart';
import 'project_registers.dart';
import 'project_ui.dart';

/// Stage gates with their evidence, the decisions, the registers and the
/// benefits measured after the work.
class ProjectGovernanceTab extends StatelessWidget {
  const ProjectGovernanceTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  Widget build(BuildContext context) {
    final plan = project.plan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignTitle(context.tr('project.gov.gates')),
        if (plan.gates.isEmpty) DesignLabel(context.tr('project.gov.no_gates')),
        for (final g in plan.gates) _Gate(project, g),
        ProjectCard(
          title: context.tr('project.gov.decisions'),
          spacing: 14,
          children: [
            if (plan.decisions.isEmpty)
              DesignLabel(context.tr('project.gov.no_decisions')),
            for (final d in plan.decisions) _Decision(project, d),
          ],
        ),
        ProjectRegisters(project),
        if (plan.benefits.isNotEmpty)
          ProjectCard(
            title: context.tr('project.gov.ledger'),
            spacing: 14,
            children: [
              for (final b in plan.benefits)
                ProjectFact(
                  b.name,
                  context.tr(
                    'project.gov.benefit_line',
                    namedArgs: {'a': b.baseline, 'b': b.target},
                  ),
                  note: [
                    if (b.status.isNotEmpty) b.status,
                    context.tr(
                      'project.gov.measure_by',
                      namedArgs: {
                        'date': projectDay(context, b.due),
                        'who': project.firstName(b.owner),
                      },
                    ),
                  ].join(' · '),
                ),
              DesignLabel(context.tr('project.gov.ledger_note')),
            ],
          ),
      ],
    );
  }
}

class _Gate extends ConsumerWidget {
  const _Gate(this.project, this.gate);
  final ProjectDetail project;
  final StageGate gate;

  String _status(BuildContext context, GateStatus s) =>
      context.tr('project.gate_status.${s.code}');

  void _set(BuildContext context, WidgetRef ref, GateStatus to) {
    final status = _status(context, to);
    saveProject(
      context,
      ref,
      project.id,
      (e) => e.setGate(gate.id, to, outcome: status),
      done: context.tr(
        'project.gov.gate_set',
        namedArgs: {'name': gate.name, 'st': status},
      ),
      undo: true,
    );
  }

  void _reject(BuildContext context, WidgetRef ref) {
    final status = _status(context, GateStatus.rejected);
    final done = context.tr(
      'project.gov.gate_set',
      namedArgs: {'name': gate.name, 'st': status},
    );
    showPlanForm(
      context,
      ref,
      project.id,
      title: context.tr('project.gov.reject_title'),
      fields: [
        FormFieldSpec.text(
          'reason',
          context.tr('project.f.reason'),
          required: true,
        ),
      ],
      button: context.tr('project.reject'),
      change: (e, v) => e.setGate(
        gate.id,
        GateStatus.rejected,
        reason: v.text('reason'),
        outcome: status,
      ),
      done: (_) => done,
      undo: true,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = gate;
    final decide = project.can.decide && !project.plan.closed;
    final all = g.ready == g.evidence.length;
    final counted = context.tr(
      'project.gov.evidence_count',
      namedArgs: {'n': '${g.ready}', 'of': '${g.evidence.length}'},
    );
    return ProjectCard(
      title: g.name,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StateChip(_status(context, g.status), switch (g.status) {
              GateStatus.approved => DesignColor.green,
              GateStatus.rejected => DesignColor.red,
              GateStatus.notStarted => context.muted,
              _ => DesignColor.amber,
            }),
            if (g.mandatory) DesignLabel(context.tr('project.gov.mandatory')),
          ],
        ),
        for (final (i, e) in g.evidence.indexed)
          CheckboxListTile(
            value: e.done,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(e.name, style: const TextStyle(fontSize: 14.5)),
            onChanged: !decide || g.status == GateStatus.approved
                ? null
                : (on) => saveProject(
                    context,
                    ref,
                    project.id,
                    (edit) => edit.tickGate(g.id, i, on ?? false),
                  ),
          ),
        for (final c in g.conditions)
          DesignLabel(
            context.tr(
              'project.gov.condition',
              namedArgs: {
                'text': c.text,
                'who': project.firstName(c.owner),
                'date': projectShortDay(context, c.due),
              },
            ),
            color: DesignColor.amber,
          ),
        ...switch (g.status) {
          GateStatus.requested => [
            DesignLabel(counted),
            if (decide) ...[
              if (!all) DesignLabel(context.tr('project.gov.need_evidence')),
              DesignButton(
                context.tr('project.approve'),
                icon: TmsIcons.check,
                onPressed: all
                    ? () => _set(context, ref, GateStatus.approved)
                    : null,
              ),
              DesignButton(
                context.tr('project.gov.approve_conditions'),
                secondary: true,
                onPressed: () => _set(context, ref, GateStatus.conditional),
              ),
              DesignButton(
                context.tr('project.reject'),
                secondary: true,
                onPressed: () => _reject(context, ref),
              ),
            ],
          ],
          GateStatus.notStarted => [
            if (decide)
              DesignButton(
                context.tr('project.gov.request'),
                secondary: true,
                onPressed: () => _set(context, ref, GateStatus.requested),
              ),
          ],
          _ => [
            DesignLabel(
              [
                project.firstName(g.decidedBy),
                projectDay(context, g.at),
                if ((g.reason ?? '').isNotEmpty) g.reason!,
              ].join(' · '),
            ),
          ],
        },
      ],
    );
  }
}

class _Decision extends ConsumerWidget {
  const _Decision(this.project, this.decision);
  final ProjectDetail project;
  final ProjectDecision decision;

  /// The plan keeps these two in English; a gate's outcome reads as it was
  /// recorded.
  String _outcome(BuildContext context) => switch (decision.decision) {
    'Approved' => context.tr('project.change_status.approved'),
    'Declined' => context.tr('project.declined'),
    final other => other,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = decision;
    void decide({required bool approve}) => saveProject(
      context,
      ref,
      project.id,
      (e) => e.decide(d.id, approve: approve),
      done: context.tr('project.saved'),
      undo: true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(d.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        DesignLabel(
          !d.decided
              ? context.tr(
                  'project.gov.pending_meta',
                  namedArgs: {
                    'a': projectDay(context, d.requested),
                    'b': projectDay(context, d.requiredBy),
                  },
                )
              : [
                  context.tr(
                    'project.gov.decided_meta',
                    namedArgs: {
                      'd': _outcome(context),
                      'who': project.firstName(d.by),
                      'date': projectDay(context, d.at),
                    },
                  ),
                  if (d.version case final v?)
                    context.tr(
                      'project.gov.on_version',
                      namedArgs: {'v': '$v'},
                    ),
                  if (d.reason.isNotEmpty) d.reason,
                ].join(' · '),
        ),
        if (!d.decided && project.can.decide && !project.plan.closed)
          Row(
            spacing: 8,
            children: [
              KitMiniButton(
                context.tr('project.approve'),
                primary: true,
                onPressed: () => decide(approve: true),
              ),
              KitMiniButton(
                context.tr('project.decline'),
                onPressed: () => decide(approve: false),
              ),
            ],
          ),
      ],
    );
  }
}
