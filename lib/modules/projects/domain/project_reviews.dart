import 'project_plan.dart';

/// A deliverable waiting for the signed-in person to accept or return,
/// listed under "Project work" in Approvals.
class ProjectReview {
  const ProjectReview({
    required this.projectId,
    required this.project,
    required this.deliverableId,
    required this.name,
    required this.from,
    this.sentAt,
  });

  final String projectId, project, deliverableId, name;

  /// Who sent it, by name.
  final String from;
  final DateTime? sentAt;
}

/// Who confirms [d]: its reviewer, else the person who accepts the
/// project's work, but never its owner. Empty when nobody else is named.
String confirmerOf(ProjectDetail p, Deliverable d) {
  if (d.reviewer.isNotEmpty && d.reviewer != d.owner) return d.reviewer;
  return p.acceptOwner != d.owner ? p.acceptOwner : '';
}

/// Submitted deliverables in [p] that wait on its viewer, as the web's
/// Approvals lists them. Drafts and closed projects have none.
/// [nameOf] names people the plan doesn't list.
List<ProjectReview> reviewsWaiting(
  ProjectDetail p, {
  bool draft = false,
  String Function(String id)? nameOf,
}) {
  if (draft || p.closed || p.me.isEmpty) return const [];
  String name(String id) => p.people[id] ?? nameOf?.call(id) ?? id;
  return [
    for (final d in p.deliverables)
      if (d.state == DeliverableState.submitted &&
          d.owner != p.me &&
          confirmerOf(p, d) == p.me)
        ProjectReview(
          projectId: p.id,
          project: p.name,
          deliverableId: d.id,
          name: d.name,
          from: name(d.submittedBy ?? d.owner),
          sentAt: d.submittedAt,
        ),
  ];
}

/// Newest first, as on the web.
List<ProjectReview> newestReviews(Iterable<ProjectReview> reviews) =>
    reviews.toList()..sort(
      (a, b) => (b.sentAt ?? DateTime(0)).compareTo(a.sentAt ?? DateTime(0)),
    );
