part of 'plan_editor.dart';

/// Deliverables and who confirms them.
extension ReviewEdits on PlanEditor {
  /// Nobody confirms their own work, so a new owner who was asked to is
  /// left out.
  void giveDeliverable(String id, String owner) {
    final d = plan.deliverable(id)!..owner = owner;
    d
      ..reviewer = plan.confirmersOf(d, managers).first
      ..note('Owner changed to ${nameOf(owner)}');
    _log('${d.name}: owner changed');
  }

  /// This deliverable's own confirmers. Naming the same people as the
  /// project's makes it follow the project again.
  void setReviewers(String id, List<String> people) {
    final d = plan.deliverable(id)!;
    final usual = plan.confirmers.where((x) => x != d.owner).toSet();
    final same = people.length == usual.length && usual.every(people.contains);
    d
      ..reviewers = same ? [] : [...people]
      ..reviewer = people.first
      ..note('Confirmed by ${people.map(nameOf).join(', ')}');
    _log('${d.name}: who confirms it changed');
  }

  /// An edit that matters: the approval no longer covers it.
  void materialEdit(String id) {
    final d = plan.deliverable(id)!;
    d
      ..version += 1
      ..state = DeliverableState.changed
      ..note(
        'Edited — now v${d.version}; approval of v${d.acceptedVersion} no '
        'longer covers it',
      );
    _log('Material edit to ${d.name}');
  }

  // The server applies the four below over `deliverable-action`; the local
  // preview applies them here.

  void submit(String id) {
    final d = plan.deliverable(id)!
      ..state = DeliverableState.submitted
      ..submittedBy = me
      ..submittedAt = today()
      ..approvals = []
      ..returnReason = '';
    d.note('Submitted v${d.version} for review');
    _log('Submitted “${d.name}” v${d.version} for review');
  }

  void accept(String id) {
    final d = plan.deliverable(id)!;
    final at = isoDay(today());
    if (!plan.confirm(d, me, managers, at)) {
      d.note('${nameOf(me)} accepted v${d.version}');
      _log('${nameOf(me)} accepted “${d.name}” v${d.version}');
      return;
    }
    d
      ..state = DeliverableState.accepted
      ..acceptedVersion = d.version
      ..acceptedBy = me
      ..acceptedAt = today()
      ..note('Accepted v${d.version}');
    _log('Accepted “${d.name}” v${d.version}');
  }

  void giveBack(String id, String reason) {
    final d = plan.deliverable(id)!
      ..state = DeliverableState.returned
      ..approvals = []
      ..returnReason = reason;
    d.note('Returned v${d.version}: $reason');
    _log('Returned “${d.name}”: $reason');
  }

  void addEvidence(String id, String name, {String? fileId, String? url}) {
    final d = plan.deliverable(id)!;
    d.evidence.add(
      EvidenceFile(
        name: name,
        at: isoDay(today()),
        rest: {'file_id': ?fileId, 'url': ?url},
      ),
    );
    if (d.state == DeliverableState.accepted) {
      d
        ..version += 1
        ..state = DeliverableState.changed;
    }
    _log('Evidence added to “${d.name}”: $name');
  }
}
