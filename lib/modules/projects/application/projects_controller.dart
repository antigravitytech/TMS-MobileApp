import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../tasks/application/tasks_controller.dart';
import '../data/projects_repository.dart';
import '../domain/project.dart';

/// Every project the user can see. A new project is added here without
/// reloading it.
final projectsProvider =
    AsyncNotifierProvider.autoDispose<ProjectsController, List<ProjectItem>>(
      ProjectsController.new,
      retry: (_, _) => null,
    );

class ProjectsController extends AsyncNotifier<List<ProjectItem>> {
  @override
  Future<List<ProjectItem>> build() =>
      guardSession(ref, () => ref.watch(projectsRepositoryProvider).list());

  Future<ProjectItem> create(String name) async {
    final project = await guardSession(
      ref,
      () => ref.read(projectsRepositoryProvider).create(name),
    );
    if (ref.mounted) {
      state = AsyncData([...?state.value, project]);
      // New task's project picker should offer it.
      ref
        ..invalidate(taskOptionsProvider)
        ..invalidate(projectListProvider);
    }
    return project;
  }
}

/// The projects the server returns for a filter, for the Projects screen.
final projectListProvider = FutureProvider.autoDispose
    .family<List<ProjectItem>, ProjectFilter>(
      (ref, filter) => guardSession(
        ref,
        () => ref.watch(projectsRepositoryProvider).list(filter),
      ),
      retry: (_, _) => null,
    );

enum ProjectSort { newest, oldest, updated, name }

/// How the Projects screen is searched, narrowed and ordered.
class ProjectListView {
  const ProjectListView({
    this.filter = (mine: true, teamId: null, ownerId: null, confidential: null),
    this.query = '',
    this.mode,
    this.health,
    this.sort = ProjectSort.newest,
    this.cleared = 0,
  });

  final ProjectFilter filter;
  final String query;

  /// The level of detail, and the health shown on the card.
  final String? mode;
  final ProjectHealth? health;
  final ProjectSort sort;

  /// How often it was cleared, so the search box empties with it.
  final int cleared;

  /// How many filters are on, search and "mine" aside.
  int get narrowed => [
    mode,
    health,
    filter.teamId,
    filter.ownerId,
    filter.confidential,
  ].nonNulls.length;

  bool get searching => narrowed > 0 || query.trim().isNotEmpty;

  ProjectListView copyWith({
    ProjectFilter? filter,
    String? query,
    String? Function()? mode,
    ProjectHealth? Function()? health,
    ProjectSort? sort,
  }) => ProjectListView(
    filter: filter ?? this.filter,
    query: query ?? this.query,
    mode: mode == null ? this.mode : mode(),
    health: health == null ? this.health : health(),
    sort: sort ?? this.sort,
    cleared: cleared,
  );

  /// [projects] as the screen lists them.
  List<ProjectItem> apply(List<ProjectItem> projects) {
    final words = query.trim().toLowerCase();
    final old = DateTime(0);
    return [
      for (final p in projects)
        if ((mode == null || p.mode == mode) &&
            (health == null || p.health == health) &&
            '${p.name} ${p.outcome}'.toLowerCase().contains(words))
          p,
    ]..sort(
      (a, b) => switch (sort) {
        ProjectSort.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        ProjectSort.updated => (b.updatedAt ?? old).compareTo(
          a.updatedAt ?? old,
        ),
        ProjectSort.newest => (b.createdAt ?? old).compareTo(
          a.createdAt ?? old,
        ),
        ProjectSort.oldest => (a.createdAt ?? old).compareTo(
          b.createdAt ?? old,
        ),
      },
    );
  }
}

final projectListViewProvider =
    NotifierProvider.autoDispose<ProjectListViewController, ProjectListView>(
      ProjectListViewController.new,
    );

class ProjectListViewController extends Notifier<ProjectListView> {
  @override
  ProjectListView build() => const ProjectListView();

  void search(String query) => state = state.copyWith(query: query);
  void sortBy(ProjectSort sort) => state = state.copyWith(sort: sort);

  /// Only mine, or every project I can see.
  void showMine(bool mine) => state = state.copyWith(
    filter: (
      mine: mine,
      teamId: state.filter.teamId,
      ownerId: state.filter.ownerId,
      confidential: state.filter.confidential,
    ),
  );

  void narrow({
    required String? mode,
    required ProjectHealth? health,
    required String? teamId,
    required String? ownerId,
    required bool? confidential,
  }) => state = state.copyWith(
    mode: () => mode,
    health: () => health,
    filter: (
      mine: state.filter.mine,
      teamId: teamId,
      ownerId: ownerId,
      confidential: confidential,
    ),
  );

  void clear() => state = ProjectListView(
    filter: _only(state),
    sort: state.sort,
    cleared: state.cleared + 1,
  );

  static ProjectFilter _only(ProjectListView view) =>
      (mine: view.filter.mine, teamId: null, ownerId: null, confidential: null);
}
