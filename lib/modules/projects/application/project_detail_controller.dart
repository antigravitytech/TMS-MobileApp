import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/project_detail_repository.dart';
import '../domain/project_plan.dart';
import '../domain/project_rules.dart';
import 'projects_controller.dart';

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

  Future<void> _change(
    ProjectDetail Function(ProjectDetail, DateTime) edit,
  ) async {
    final current = state.value;
    if (current == null) return;
    final next = edit(current, DateTime.now());
    try {
      final saved = await guardSession(
        ref,
        () => _repository.save(current, next),
      );
      if (!ref.mounted) return;
      state = AsyncData(saved);
      // Cards show the project's health and progress.
      ref.invalidate(projectsProvider);
    } on AccountFailure catch (failure) {
      if (failure.type == NetworkFailureType.conflict && ref.mounted) {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }

  /// Applies a plan change, such as a controls workflow step, and saves it.
  Future<void> edit(ProjectDetail Function(ProjectDetail, DateTime) edit) =>
      _change(edit);

  Future<void> submit(Deliverable d) => _change((p, now) => p.submit(d, now));

  Future<void> accept(Deliverable d) => _change((p, now) => p.accept(d, now));

  Future<void> returnFor(Deliverable d, String reason) =>
      _change((p, now) => p.returnFor(d, reason.trim(), now));

  Future<void> addEvidence(Deliverable d, String file) =>
      _change((p, now) => p.addEvidence(d, file, now));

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

  Future<void> close(String lesson) =>
      _change((p, now) => p.close(lesson.trim(), now));

  Future<void> reopen(String reason) =>
      _change((p, now) => p.reopen(reason.trim(), now));
}
