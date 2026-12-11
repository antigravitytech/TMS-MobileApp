import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/project_detail_repository.dart';
import '../domain/plan_task_rules.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/project_rules.dart';
import 'projects_controller.dart';

/// Project work waiting for me, for Approvals' "Project work" section.
final projectReviewsProvider = FutureProvider.autoDispose<List<ProjectReview>>(
  (ref) => guardSession(
    ref,
    () => ref.watch(projectDetailRepositoryProvider).reviews(),
  ),
  retry: (_, _) => null,
);

/// The project a card opened: its id and name, shown while it loads.
/// A part of the project page another screen can open it on. The page
/// picks the tab that holds it in the project's mode.
enum ProjectSection { work, files, people }

typedef OpenedProjectRef = ({String id, String name, ProjectSection? section});

final openedProjectProvider =
    NotifierProvider<OpenedProject, OpenedProjectRef?>(OpenedProject.new);

class OpenedProject extends Notifier<OpenedProjectRef?> {
  @override
  OpenedProjectRef? build() => null;

  /// Opens a project, on [section] when given, otherwise on its first tab.
  void open(String id, String name, {ProjectSection? section}) =>
      state = (id: id, name: name, section: section);
}

/// The catalog key of what's wrong with a change, or null.
String? projectChangeError({String? reason, String? name, String? lesson}) {
  if (reason != null && reason.trim().isEmpty) return 'project.need_reason';
  if (name != null && name.trim().isEmpty) return 'project.need_name';
  if (lesson != null && lesson.trim().isEmpty) return 'project.need_lesson';
  return null;
}

final projectDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectDetailController, ProjectDetail, String>(
      ProjectDetailController.new,
      retry: (_, _) => null,
    );

/// One project's plan. Each change is saved whole; when someone else saved
/// first, the plan reloads and the change fails with a conflict.
class ProjectDetailController extends AsyncNotifier<ProjectDetail> {
  ProjectDetailController(this.projectId);
  final String projectId;

  ProjectDetailRepository get _repository =>
      ref.read(projectDetailRepositoryProvider);

  @override
  Future<ProjectDetail> build() => guardSession(
    ref,
    () => ref.watch(projectDetailRepositoryProvider).load(projectId),
  );

  Future<void> _change(ProjectDetail Function(ProjectDetail, DateTime) edit) =>
      _store(
        (current) => _repository.save(current, edit(current, DateTime.now())),
      );

  /// Saves through [write] and shows its result. A conflict reloads the plan.
  Future<void> _store(
    Future<ProjectDetail> Function(ProjectDetail current) write,
  ) async {
    final current = state.value;
    if (current == null) return;
    try {
      final saved = await guardSession(ref, () => write(current));
      if (!ref.mounted) return;
      state = AsyncData(saved);
      // Cards show the project's health and progress, and Approvals what
      // still waits for review.
      ref
        ..invalidate(projectsProvider)
        ..invalidate(projectReviewsProvider);
    } on AccountFailure catch (failure) {
      if (failure.type == NetworkFailureType.conflict && ref.mounted) {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }

  Future<void> _act(
    Deliverable d,
    DeliverableAction action, [
    String text = '',
  ]) => _store((current) => _repository.act(current, d, action, text: text));

  /// Applies a plan change, such as a controls workflow step, and saves it.
  Future<void> edit(ProjectDetail Function(ProjectDetail, DateTime) edit) =>
      _change(edit);

  Future<void> submit(Deliverable d) => _act(d, DeliverableAction.submit);

  Future<void> accept(Deliverable d) => _act(d, DeliverableAction.accept);

  Future<void> returnFor(Deliverable d, String reason) =>
      _act(d, DeliverableAction.giveBack, reason);

  Future<void> addEvidence(Deliverable d, String file) =>
      _act(d, DeliverableAction.evidence, file);

  Future<void> addDeliverable({
    required String name,
    required String owner,
    String accept = '',
  }) => _change(
    (p, now) => p.addDeliverable(
      'd${now.microsecondsSinceEpoch}',
      name: name.trim(),
      owner: owner,
      accept: accept.trim(),
      now: now,
    ),
  );

  /// Adds a task under a deliverable, as the Work tab's quick add does.
  /// Without one, the task goes under a deliverable named after the
  /// project, made in the same save.
  Future<void> addTask({
    required String title,
    String? deliverable,
    required String owner,
  }) => _change((p, now) {
    final made = 'd${now.microsecondsSinceEpoch}';
    final plan = deliverable == null ? p.withDeliverable(made) : p;
    return plan.addPlanTask(
      't${now.microsecondsSinceEpoch}',
      title: title,
      deliverable: deliverable ?? made,
      owner: owner,
      now: now,
    );
  });

  Future<void> addMilestone({required String title, required DateTime date}) =>
      _change(
        (p, now) => p.addMilestone(
          'm${now.microsecondsSinceEpoch}',
          title: title,
          date: date,
          now: now,
        ),
      );

  Future<void> close(String lesson) =>
      _change((p, now) => p.close(lesson.trim(), now));

  Future<void> reopen(String reason) =>
      _change((p, now) => p.reopen(reason.trim(), now));
}
