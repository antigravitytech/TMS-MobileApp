part of 'plan_editor.dart';

/// Money, baselines, governance and reports.
extension ControlEdits on PlanEditor {
  /// Records a cost or a commitment. False when the invoice is a duplicate.
  bool addEntry({
    required EntryKind kind,
    required double amount,
    required String label,
    String? consumes,
    String? invoice,
  }) {
    final actual = kind == EntryKind.actual;
    final added = plan.budget.add(
      BudgetEntry(
        id: newPlanId(actual ? 'c' : 'k'),
        kind: kind,
        amount: amount,
        label: label.trim(),
        consumes: consumes,
        externalId: invoice,
        by: actual ? me : null,
        at: today(),
      ),
    );
    if (added) {
      _log(
        '${actual ? 'Cost' : 'Commitment'} recorded: ${label.trim()} '
        '${_naira(amount)}',
      );
    }
    return added;
  }

  /// Once a cost baseline is approved, the budget moves by change request.
  bool get budgetNeedsApproval =>
      plan.advanced && plan.costBaseline != null && plan.budget.cap > 0;

  void setBudget(double to) {
    final was = plan.budget.cap;
    if (budgetNeedsApproval) {
      requestChange(
        title: 'Budget from ${_naira(was)} to ${_naira(to)}',
        cost: to - was,
      );
      return;
    }
    plan.budget.setCap(to);
    _log(
      was > 0
          ? 'Budget changed from ${_naira(was)} to ${_naira(to)}'
          : 'Budget set to ${_naira(to)}',
    );
  }

  /// Freezes today's dates. Nothing happens when they can't be worked out.
  bool approveBaseline() {
    if (!plan.captureBaseline('Approved', me)) return false;
    _log('Baseline v${plan.baselines.last.version} approved');
    return true;
  }

  void addRisk({
    required bool issue,
    required String title,
    required String next,
    required String owner,
  }) {
    plan.risks.add(
      ProjectRisk(
        id: newPlanId('r'),
        title: title.trim(),
        owner: owner,
        opened: today(),
        issue: issue,
        next: next.trim().isEmpty ? '—' : next.trim(),
      ),
    );
    _log('${issue ? 'Issue' : 'Risk'} added: ${title.trim()}');
  }

  void closeRisk(String id) {
    final r = plan.risks.firstWhere((r) => r.id == id)..open = false;
    _log('Closed: ${r.title}');
  }

  void requestChange({
    required String title,
    int days = 0,
    double cost = 0,
    String deliverable = '',
  }) {
    plan.changes.add(
      ScopeChange(
        id: newPlanId('ch'),
        title: title.trim(),
        by: me,
        at: today(),
        days: days,
        cost: cost,
        deliverables: [if (deliverable.trim().isNotEmpty) deliverable.trim()],
        milestones: [for (final m in plan.milestones) m.name],
        approvers: [plan.acceptOwner],
      ),
    );
    _log('Change requested: ${title.trim()}');
  }

  /// Asks for a delay seen in the preview to be accepted into the plan.
  void requestSlip({
    required String title,
    required String task,
    required int slip,
    required int projectDays,
    required List<String> milestones,
  }) {
    plan.changes.add(
      ScopeChange(
        id: newPlanId('ch'),
        title: title,
        by: me,
        at: today(),
        days: projectDays,
        milestones: milestones,
        approvers: [plan.acceptOwner],
        slipTask: task,
        slipDays: slip,
      ),
    );
    _log('Change request raised from Delay Ripple');
  }

  /// Approving a change applies it: the delay, the new work and the cost
  /// join the plan, and a new baseline is frozen.
  void decideChange(String id, {required bool approve}) {
    final change = plan.changes.firstWhere((c) => c.id == id)
      ..status = approve ? ChangeStatus.approved : ChangeStatus.rejected
      ..decidedBy = me
      ..decidedAt = today();
    if (approve) {
      if (change.slipTask != null) {
        plan.task(change.slipTask)?.duration += change.slipDays;
      } else {
        _addChangedWork(change);
      }
      if (change.cost != 0) plan.budget.extend(change.cost);
      plan.captureBaseline('Revision after change: ${change.title}', me);
    }
    _log('Change ${approve ? 'approved' : 'rejected'}: ${change.title}');
  }

  /// New deliverables go before the last one: they wait for the work
  /// before them, and what followed that work waits for them.
  void _addChangedWork(ScopeChange change) {
    final all = plan.deliverables;
    final before = all.length > 1 ? all[all.length - 2] : all.firstOrNull;
    final owner = managers.firstOrNull ?? me;
    for (final name in change.deliverables) {
      final d = _newDeliverable(name, owner, phase: before?.phase);
      all.insert(before == null ? 0 : all.indexOf(before) + 1, d);
      final anchor = plan.tasks
          .where((t) => t.deliverable == before?.id)
          .lastOrNull;
      final task = PlanTask(
        id: newPlanId('t'),
        title: name,
        deliverable: d.id,
        owner: owner,
        duration: math.max(1, change.days),
        effort: change.days * 6,
        start: plan.start,
        deps: [if (anchor != null) waitFor(anchor.id)],
      );
      plan.tasks.add(task);
      final follower = plan.tasks
          .where(
            (t) =>
                anchor != null &&
                t.deliverable != d.id &&
                t.deps.any((x) => x.id == anchor.id),
          )
          .firstOrNull;
      if (follower != null) {
        follower.deps = [...follower.deps, waitFor(task.id)];
      }
    }
  }

  void tickGate(String id, int index, bool done) {
    final e = plan.gates.firstWhere((g) => g.id == id).evidence[index]
      ..done = done;
    _log('Gate evidence ${done ? 'ticked' : 'unticked'}: ${e.name}');
  }

  /// [outcome] is how the decision reads in the decisions list.
  void setGate(
    String id,
    GateStatus to, {
    String reason = '',
    String outcome = '',
  }) {
    final g = plan.gates.firstWhere((g) => g.id == id);
    final was = g.status;
    if (to == GateStatus.conditional) {
      g.conditions = [
        for (final e in g.evidence)
          if (!e.done)
            (
              text: e.name,
              owner: plan.acceptOwner,
              due: addWorkingDays(today(), 3),
            ),
      ];
    }
    g
      ..status = to
      ..decidedBy = me
      ..at = today()
      ..reason = reason.isEmpty ? null : reason;
    if (to == GateStatus.requested) {
      g.requested = today();
    } else {
      plan.decisions.add(
        ProjectDecision(
          id: newPlanId('dc'),
          title: g.name,
          decided: true,
          decision: outcome.isEmpty ? to.code : outcome,
          by: me,
          at: today(),
          reason: reason,
        ),
      );
    }
    _log('Gate “${g.name}”: ${was.code} → ${to.code}');
  }

  void decide(String id, {required bool approve}) {
    final d = plan.decisions.firstWhere((d) => d.id == id);
    d
      ..decided = true
      ..decision = approve ? 'Approved' : 'Declined'
      ..by = me
      ..at = today();
    _log('Decision: ${d.title} — ${d.decision}');
  }

  void requestBooking(String skill, int hours) {
    plan.bookings.add(
      CapacityBooking(id: newPlanId('bk'), skill: skill, hours: hours),
    );
    _log('Booking requested');
  }

  void approveBooking(String id) {
    plan.bookings.firstWhere((b) => b.id == id).pending = false;
    _log('Booking approved');
  }

  void saveSnapshot(String narrative) {
    plan.snapshots.insert(0, snapshotOf(plan, narrative.trim()));
    _log('Weekly report snapshot saved');
  }

  void overrideHealth(String status, DateTime expires, String reason) {
    plan.override = (
      status: status,
      reason: reason.trim(),
      expires: dayOf(expires),
      by: me,
    );
    _log(
      'Health override: $status until ${isoDay(expires)} — ${reason.trim()}',
    );
  }

  void removeOverride() {
    plan.override = null;
    _log('Health override removed');
  }

  /// [name] is the rule's wording, for the history.
  void switchAutomation(String rule, bool on, String name) {
    plan.automations[rule] = on;
    _log('Automation ${on ? 'switched on' : 'switched off'}: $name');
  }

  /// Makes a rescue option the plan, and freezes a new baseline.
  void commitRescue(RescueOption option) {
    for (final MapEntry(:key, :value) in option.changes.entries) {
      final t = plan.task(key);
      if (t == null) continue;
      if (value.duration case final days?) t.duration = days;
      if (value.cancelled) t.state = PlanTaskState.cancelled;
    }
    if (option.kind == RescueKind.scope) {
      plan.deliverable(option.deliverable)?.state = DeliverableState.cancelled;
    }
    if (option.cost > 0) plan.budget.remaining += option.cost;
    plan.captureBaseline('Scenario committed: ${option.kind.name}', me);
    _log('Scenario committed: ${option.kind.name}');
  }
}
