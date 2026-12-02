import 'project_controls.dart';
import 'project_plan.dart';
import 'project_rules.dart';
import 'rescue_rules.dart';

/// Plan control changes. Each adds an activity line in the plan's own
/// English, as the web app does.
extension ControlsWorkflow on ProjectDetail {
  ProjectDetail _log(
    ProjectControls controls,
    String line,
    DateTime now, {
    List<PlanTask>? tasks,
    List<Deliverable>? deliverables,
    String? mode,
  }) => copyWith(
    controls: controls,
    tasks: tasks,
    deliverables: deliverables,
    mode: mode,
    activity: [...activity, (at: now, who: me, text: line)],
  );

  ProjectDetail changeMode(String to, DateTime now) =>
      _log(controls, 'Mode changed from $mode to $to', now, mode: to);

  ProjectDetail addEntry(BudgetEntry entry, DateTime now) => _log(
    controls.copyWith(entries: [...controls.entries, entry]),
    '${entry.kind == EntryKind.actual ? 'Expense' : 'Commitment'} added: ${entry.label}',
    now,
  );

  /// Freezes today's plan as the next baseline version.
  ProjectDetail approveBaseline(DateTime now, {String note = ''}) {
    final version = (controls.baselines.lastOrNull?.version ?? 0) + 1;
    final baseline = Baseline(
      version: version,
      at: now,
      by: me,
      note: note,
      tasks: {for (final t in tasks) t.id: (t.start, t.end)},
      milestones: {
        for (final m in milestones) m.id: milestoneForecast(this, m) ?? m.date,
      },
    );
    return _log(
      controls.copyWith(baselines: [...controls.baselines, baseline]),
      'Baseline v$version approved',
      now,
    );
  }

  ProjectDetail addRisk(ProjectRisk risk, DateTime now) => _log(
    controls.copyWith(risks: [...controls.risks, risk]),
    '${risk.issue ? 'Issue' : 'Risk'} raised: ${risk.title}',
    now,
  );

  ProjectDetail closeRisk(ProjectRisk risk, DateTime now) => _log(
    controls.copyWith(
      risks: [
        for (final r in controls.risks)
          r.id == risk.id
              ? ProjectRisk(
                  id: r.id,
                  title: r.title,
                  owner: r.owner,
                  opened: r.opened,
                  issue: r.issue,
                  impact: r.impact,
                  likelihood: r.likelihood,
                  next: r.next,
                  open: false,
                )
              : r,
      ],
    ),
    'Closed: ${risk.title}',
    now,
  );

  ProjectDetail requestChange(ScopeChange change, DateTime now) => _log(
    controls.copyWith(changes: [...controls.changes, change]),
    'Change requested: ${change.title}',
    now,
  );

  ProjectDetail decideChange(ScopeChange change, bool approve, DateTime now) =>
      _log(
        controls.copyWith(
          changes: [
            for (final c in controls.changes)
              c.id == change.id
                  ? ScopeChange(
                      id: c.id,
                      title: c.title,
                      by: c.by,
                      at: c.at,
                      days: c.days,
                      cost: c.cost,
                      status: approve
                          ? ChangeStatus.approved
                          : ChangeStatus.rejected,
                    )
                  : c,
          ],
        ),
        'Change ${approve ? 'approved' : 'rejected'}: ${change.title}',
        now,
      );

  ProjectDetail setGate(
    StageGate gate,
    GateStatus status,
    DateTime now, {
    String reason = '',
  }) => _log(
    controls.copyWith(
      gates: [
        for (final g in controls.gates)
          g.id == gate.id
              ? StageGate(
                  id: g.id,
                  name: g.name,
                  mandatory: g.mandatory,
                  status: status,
                  evidence: g.evidence,
                  decidedBy: status == GateStatus.requested ? g.decidedBy : me,
                  at: now,
                  reason: reason,
                )
              : g,
      ],
    ),
    'Gate ${gate.name}: ${status.name}${reason.isEmpty ? '' : ' — $reason'}',
    now,
  );

  ProjectDetail decide(ProjectDecision decision, bool approve, DateTime now) =>
      _log(
        controls.copyWith(
          decisions: [
            for (final d in controls.decisions)
              d.id == decision.id
                  ? ProjectDecision(
                      id: d.id,
                      title: d.title,
                      decided: true,
                      decision: approve ? 'approved' : 'declined',
                      by: me,
                      at: now,
                      requested: d.requested,
                      requiredBy: d.requiredBy,
                      affects: d.affects,
                    )
                  : d,
          ],
        ),
        'Decision ${approve ? 'approved' : 'declined'}: ${decision.title}',
        now,
      );

  ProjectDetail saveSnapshot(String narrative, DateTime now) => _log(
    controls.copyWith(
      snapshots: [
        ...controls.snapshots,
        (id: 's${now.microsecondsSinceEpoch}', at: now, narrative: narrative),
      ],
    ),
    'Weekly report saved',
    now,
  );

  /// Applies a rescue option to the live plan and freezes a new baseline.
  ProjectDetail commitRescue(RescueOption option, DateTime now) {
    final next = switch (option.kind) {
      RescueKind.keep => this,
      RescueKind.capacity => copyWith(
        tasks: [
          for (final t in tasks)
            t.title == option.subject
                ? PlanTask(
                    id: t.id,
                    title: t.title,
                    deliverable: t.deliverable,
                    owner: t.owner,
                    start: t.start,
                    duration: (t.duration * .7).floor().clamp(1, t.duration),
                    state: t.state,
                    effort: t.effort,
                    deps: t.deps,
                    blocker: t.blocker,
                  )
                : t,
        ],
      ),
      RescueKind.scope => copyWith(
        deliverables: [
          for (final d in deliverables)
            d.name == option.subject
                ? d.copyWith(state: DeliverableState.cancelled)
                : d,
        ],
        tasks: [
          for (final t in tasks)
            if (deliverables.any(
              (d) => d.id == t.deliverable && d.name == option.subject,
            ))
              PlanTask(
                id: t.id,
                title: t.title,
                deliverable: t.deliverable,
                owner: t.owner,
                start: t.start,
                duration: t.duration,
                state: PlanTaskState.cancelled,
                effort: t.effort,
                deps: t.deps,
              )
            else
              t,
        ],
      ),
    };
    return next.approveBaseline(now, note: 'Rescue: ${option.kind.name}');
  }
}
