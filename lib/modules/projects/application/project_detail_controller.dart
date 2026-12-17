import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../admin/application/admin_controller.dart'
    show canManageWorkspaceProvider;
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../tasks/application/tasks_controller.dart';
import '../data/project_detail_repository.dart';
import '../domain/plan_editor.dart';
import '../domain/project_capacity.dart';
import '../domain/project_detail.dart';
import '../domain/project_plan.dart';
import '../domain/project_reviews.dart';
import '../domain/project_roles.dart';
import 'project_links_controller.dart';
import 'projects_controller.dart';

export '../data/project_detail_repository.dart' show DeliverableAction;

/// Project work waiting for me, for Approvals' "Project work" section.
final projectReviewsProvider = FutureProvider.autoDispose<List<ProjectReview>>(
  (ref) => guardSession(
    ref,
    () => ref.watch(projectDetailRepositoryProvider).reviews(),
  ),
  retry: (_, _) => null,
);

/// Every plan and everyone's leave, for workload across projects.
final projectCapacityProvider =
    FutureProvider.autoDispose<({List<NamedPlan> plans, List<Leave> leave})>((
      ref,
    ) async {
      final repository = ref.watch(projectDetailRepositoryProvider);
      final (plans, leave) = await guardSession(
        ref,
        () => (repository.plans(), repository.leave()).wait,
      );
      return (plans: plans, leave: leave);
    }, retry: (_, _) => null);

/// A part of the project page another screen can open it on. The page
/// picks the tab that holds it in the project's mode.
enum ProjectSection { work, files, people }

/// The project a card opened: its id and name, shown while it loads, and
/// the deliverable or task to open on top of it.
typedef OpenedProjectRef = ({
  String id,
  String name,
  ProjectSection? section,
  String? deliverable,
  String? task,
});

final openedProjectProvider =
    NotifierProvider<OpenedProject, OpenedProjectRef?>(OpenedProject.new);

class OpenedProject extends Notifier<OpenedProjectRef?> {
  @override
  OpenedProjectRef? build() => null;

  /// Opens a project, on [section] when given, otherwise on its first tab.
  void open(
    String id,
    String name, {
    ProjectSection? section,
    String? deliverable,
    String? task,
  }) => state = (
    id: id,
    name: name,
    section: section,
    deliverable: deliverable,
    task: task,
  );
}

/// My role on the project doesn't allow a change.
class PlanNotAllowed implements Exception {
  const PlanNotAllowed();
}

/// Puts the plan back as it was before a change. It fails with a conflict
/// when the plan changed again since.
typedef UndoPlan = Future<void> Function();

final projectDetailProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectDetailController, ProjectDetail, String>(
      ProjectDetailController.new,
      retry: (_, _) => null,
    );

/// One project with its plan. Changes are saved one after another, each on
/// the version the one before it made, and show at once. When someone else
/// saved first, the plan reloads and the change fails with a conflict.
class ProjectDetailController extends AsyncNotifier<ProjectDetail> {
  ProjectDetailController(this.projectId);
  final String projectId;

  Future<void> _last = Future.value();

  ProjectDetailRepository get _repository =>
      ref.read(projectDetailRepositoryProvider);

  @override
  Future<ProjectDetail> build() async {
    final project = await guardSession(
      ref,
      () => ref.watch(projectDetailRepositoryProvider).load(projectId),
    );
    if (project.info.permissions != null || project.admin) return project;
    return ProjectDetail(
      info: project.info,
      plan: project.plan,
      me: project.me,
      admin: ref.watch(canManageWorkspaceProvider),
    );
  }

  /// Runs [save] after the saves before it and shows its result.
  Future<ProjectDetail> _queued(
    Future<ProjectDetail> Function(ProjectDetail current) save,
  ) {
    // Leaving the page must not lose a save that is on its way.
    final link = ref.keepAlive();
    Future<ProjectDetail> run() async {
      final before = await future;
      try {
        final saved = await guardSession(ref, () => save(before));
        if (ref.mounted) {
          state = AsyncData(saved);
          _refreshOthers();
        }
        return saved;
      } catch (error) {
        if (ref.mounted) {
          state = AsyncData(before);
          if (error is AccountFailure &&
              error.type == NetworkFailureType.conflict) {
            await _reload();
          }
        }
        rethrow;
      } finally {
        link.close();
      }
    }

    final result = _last.then((_) => run());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Reads the project again, keeping what is shown if that fails.
  Future<void> _reload() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // The page offers a retry.
    }
  }

  /// A save also moves the real tasks, the cards and what waits for review.
  void _refreshOthers() => ref
    ..invalidate(projectsProvider)
    ..invalidate(projectListProvider)
    ..invalidate(projectReviewsProvider)
    ..invalidate(projectCapacityProvider)
    ..invalidate(tasksListProvider)
    ..invalidate(projectTasksProvider(projectId));

  /// Applies [change] to a copy of the plan and saves it. Only my own
  /// task's progress is saved by itself, which needs no rights on the plan.
  Future<UndoPlan> edit(void Function(PlanEditor edit) change) async =>
      (await _edit((e) {
        change(e);
        return true;
      }))!;

  /// Like [edit], for a change that may turn out not to apply, such as an
  /// invoice already recorded. False when it didn't; nothing is saved then.
  Future<bool> tryEdit(bool Function(PlanEditor edit) change) async =>
      await _edit(change) != null;

  Future<UndoPlan?> _edit(bool Function(PlanEditor edit) change) async {
    UndoPlan? undo;
    await _queued((before) async {
      final next = before.plan.clone();
      if (!change(before.editor(next))) return before;
      final own = ownTaskEdit(before.plan, next, before.me);
      if (own == null &&
          !planWriteAllowed(before.can, before.me, before.plan, next)) {
        throw const PlanNotAllowed();
      }
      if (ref.mounted) state = AsyncData(before.withPlan(next));
      final repository = _repository;
      final logged = next.activity.length > before.plan.activity.length;
      final saved = own == null
          ? await repository.savePlan(before, next)
          : await repository.saveTask(
              before,
              own,
              log: logged ? next.activity.first.text : null,
            );
      undo = () => _putBack(repository, before.plan, saved, own?.id);
      return saved;
    });
    return undo;
  }

  Future<void> _putBack(
    ProjectDetailRepository repository,
    ProjectPlan was,
    ProjectDetail saved,
    String? ownTask,
  ) async {
    Future<ProjectDetail> write(ProjectDetail current) => ownTask == null
        ? repository.savePlan(
            current,
            was.clone()..version = current.plan.version,
          )
        : repository.saveTask(current, was.task(ownTask)!);
    if (!ref.mounted) {
      await write(saved);
      return;
    }
    await _queued((current) {
      if (current.plan.version != saved.plan.version) {
        throw const AccountFailure(NetworkFailureType.conflict);
      }
      return write(current);
    });
  }

  /// Submits, accepts or returns a deliverable. The server decides who may.
  Future<void> act(
    String deliverable,
    DeliverableAction action, {
    String? reason,
  }) => _queued(
    (current) =>
        _repository.act(current, deliverable, action, reason: reason?.trim()),
  );

  /// Uploads [files] and attaches each to a deliverable as evidence.
  Future<void> addEvidence(
    String deliverable,
    List<({String name, String path, int size})> files,
  ) async {
    for (final file in files) {
      await _queued((current) async {
        final uploaded = await _repository.upload(
          projectId,
          file.path,
          file.name,
        );
        return _repository.act(
          current,
          deliverable,
          DeliverableAction.evidence,
          file: uploaded,
        );
      });
    }
  }

  /// Uploads a file that belongs to the project as a whole.
  Future<void> addFile(({String name, String path, int size}) file) async {
    final uploaded = await guardSession(
      ref,
      () => _repository.upload(projectId, file.path, file.name),
    );
    await edit(
      (e) => e.addFile(name: file.name, fileId: uploaded.id, url: uploaded.url),
    );
  }

  /// Runs [rule] now and answers how many things it did.
  Future<int> runAutomation(String rule) async {
    var before = 0;
    final saved = await _queued((current) {
      before = current.plan.runs.length;
      return _repository.runAutomations(current, rule: rule);
    });
    final ran = saved.plan.runs.length - before;
    return ran < 0 ? 0 : ran;
  }

  /// Changes the project's details. A new [outcome] or [start] also changes
  /// the plan, whose dates follow the start.
  Future<void> updateProject(
    ProjectChange change, {
    String? outcome,
    DateTime? start,
  }) async {
    await _queued((current) => _repository.updateProject(current, change));
    final plan = (await future).plan;
    final text = outcome ?? plan.outcome, from = start ?? plan.start;
    if (text == plan.outcome && from == plan.start) return;
    await edit((e) => e.editDetails(outcome: text, start: from));
  }

  /// Reads the project again after its people changed.
  Future<void> refresh() => _queued((current) => _repository.load(projectId));
}
