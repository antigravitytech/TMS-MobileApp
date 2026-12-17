import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/project_setup_repository.dart';
import '../domain/plan_template.dart';
import '../domain/project_detail.dart';
import '../domain/project_templates.dart';
import '../domain/work_plan.dart';

/// The workspace's own templates; the built-in ones ship with the app.
final projectTemplatesProvider =
    AsyncNotifierProvider.autoDispose<MyTemplates, List<ProjectTemplate>>(
      MyTemplates.new,
      retry: (_, _) => null,
    );

class MyTemplates extends AsyncNotifier<List<ProjectTemplate>> {
  ProjectSetupRepository get _repository =>
      ref.read(projectSetupRepositoryProvider);

  @override
  Future<List<ProjectTemplate>> build() => guardSession(
    ref,
    () => ref.watch(projectSetupRepositoryProvider).templates(),
  );

  Future<ProjectTemplate> _save(ProjectTemplate template) async {
    final saved = await guardSession(
      ref,
      () => _repository.saveTemplate(template),
    );
    if (ref.mounted) ref.invalidateSelf();
    return saved;
  }

  /// Saves a project's work as a new template named [name]. People, done
  /// work and dates are left out.
  Future<void> saveProject(ProjectDetail project, String name) => _save(
    planToTemplate(
      project.plan,
      name.trim(),
      (_) => 'Owner',
    ).copyWith(id: '', key: ''),
  );

  /// Saves the work plan being set up as a new template.
  Future<ProjectTemplate> create(ProjectTemplate plan, String name) => _save(
    plan.asTemplate().copyWith(
      id: '',
      key: '',
      name: name.trim(),
      custom: true,
    ),
  );

  /// Replaces [template] with the work plan now being set up.
  Future<ProjectTemplate> replace(
    ProjectTemplate template,
    ProjectTemplate plan,
  ) => _save(
    plan.asTemplate().copyWith(
      id: template.id,
      key: template.key,
      name: template.name,
      custom: true,
    ),
  );

  Future<void> remove(ProjectTemplate template) async {
    await guardSession(ref, () => _repository.deleteTemplate(template.id));
    if (ref.mounted) {
      state = AsyncData([
        for (final t in state.value ?? const <ProjectTemplate>[])
          if (t.id != template.id) t,
      ]);
    }
  }
}
