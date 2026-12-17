part of 'plan_editor.dart';

/// Who confirms the work, and handing it over when someone leaves.
extension TeamEdits on PlanEditor {
  /// Sets who confirms the project's work; every deliverable follows.
  void setConfirmers(List<String> people, {required bool everyone}) {
    plan
      ..acceptOwners = [...people]
      ..acceptOwner = people.first
      ..acceptRule = everyone ? 'all' : 'any';
    for (final d in plan.deliverables) {
      d.reviewer = plan.confirmersOf(d, managers).first;
    }
    _log('Work is confirmed by ${people.map(nameOf).join(', ')}');
  }

  /// Gives everything [leaving] still has to do to [to]. Others who
  /// confirm the work carry on; [to] steps in only when nobody is left.
  void handOverAll(String leaving, String to) {
    final left = [
      for (final m in managers)
        if (m != leaving) m,
    ];
    List<String> swap(List<String> ids) => ids.any((id) => id != leaving)
        ? [
            for (final id in ids)
              if (id != leaving) id,
          ]
        : [to];
    if (plan.confirmers.contains(leaving)) {
      final ids = swap(plan.confirmers);
      if (plan.acceptOwners.isNotEmpty) plan.acceptOwners = ids;
      plan.acceptOwner = ids.first;
    }
    for (final t in plan.tasks) {
      if (t.owner == leaving && t.open) t.owner = to;
    }
    for (final d in plan.deliverables) {
      if (d.state == DeliverableState.accepted) continue;
      if (d.owner == leaving) d.owner = to;
      if (d.reviewers.contains(leaving)) d.reviewers = swap(d.reviewers);
      if (d.reviewer == leaving) d.reviewer = d.reviewers.firstOrNull ?? to;
      d.reviewer = plan.confirmersOf(d, left).first;
    }
    _log(
      '${nameOf(leaving)} left the project; their work went to ${nameOf(to)}',
    );
  }

  /// Hands one task over, from the workload view.
  void handOver(String task, String to) {
    plan.task(task)!.owner = to;
    _log('Task handed to ${nameOf(to)}');
  }
}
