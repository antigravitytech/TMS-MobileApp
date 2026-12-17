import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/project_setup_repository.dart';
import '../domain/project_draft.dart';

/// My projects still being set up, newest first.
final projectDraftsProvider =
    AsyncNotifierProvider.autoDispose<ProjectDrafts, List<ProjectDraft>>(
      ProjectDrafts.new,
      retry: (_, _) => null,
    );

class ProjectDrafts extends AsyncNotifier<List<ProjectDraft>> {
  @override
  Future<List<ProjectDraft>> build() => guardSession(
    ref,
    () => ref.watch(projectSetupRepositoryProvider).drafts(),
  );

  Future<void> remove(String id) async {
    state = AsyncData([
      for (final d in state.value ?? const <ProjectDraft>[])
        if (d.id != id) d,
    ]);
    await ref.read(projectSetupRepositoryProvider).removeDraft(id);
  }
}

/// A template for the next New project wizard to start from, such as the
/// one picked in a family plan before opening the full planner. The wizard
/// takes it once.
final newProjectSeedProvider = NotifierProvider<NewProjectSeed, String?>(
  NewProjectSeed.new,
);

class NewProjectSeed extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? key) => state = key;
}

/// The draft the next New project wizard continues. It takes it once.
final continuedDraftProvider = NotifierProvider<ContinuedDraft, ProjectDraft?>(
  ContinuedDraft.new,
);

class ContinuedDraft extends Notifier<ProjectDraft?> {
  @override
  ProjectDraft? build() => null;
  void set(ProjectDraft? draft) => state = draft;
}
