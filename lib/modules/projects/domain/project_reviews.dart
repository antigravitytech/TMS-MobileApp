import 'project_plan.dart';
import 'project_roles.dart';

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

/// Submitted deliverables in [p] that still need [me] to answer, as the
/// web's Approvals lists them. Drafts and closed projects have none.
List<ProjectReview> reviewsWaiting(
  ProjectPlan p, {
  required String project,
  required String me,
  required List<String> managers,
  required String Function(String id) nameOf,
}) => [
  if (!p.draft && !p.closed && me.isNotEmpty)
    for (final d in p.deliverables)
      if (d.state == DeliverableState.submitted &&
          p.stillToConfirm(d, managers).contains(me))
        ProjectReview(
          projectId: p.projectId,
          project: project,
          deliverableId: d.id,
          name: d.name,
          from: nameOf(d.submittedBy ?? d.owner),
          sentAt: d.submittedAt,
        ),
];

/// Newest first, as on the web.
List<ProjectReview> newestReviews(Iterable<ProjectReview> reviews) =>
    reviews.toList()..sort(
      (a, b) => (b.sentAt ?? DateTime(0)).compareTo(a.sentAt ?? DateTime(0)),
    );
