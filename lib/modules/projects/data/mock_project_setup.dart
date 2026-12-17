part of 'project_setup_repository.dart';

/// Templates and drafts kept for the app session.
class MockProjectSetup implements ProjectSetupRepository {
  final List<ProjectTemplate> _templates = [];
  final Map<String, ProjectDraft> _drafts = {};

  @override
  Future<List<ProjectTemplate>> templates() async => List.of(_templates);

  @override
  Future<ProjectTemplate> saveTemplate(ProjectTemplate template) async {
    final at = _templates.indexWhere((t) => t.id == template.id);
    if (template.id.isNotEmpty && at >= 0) return _templates[at] = template;
    final id = newPlanId('tpl');
    final saved = template.copyWith(id: id, key: id, custom: true);
    _templates.add(saved);
    return saved;
  }

  @override
  Future<void> deleteTemplate(String id) async =>
      _templates.removeWhere((t) => t.id == id);

  @override
  Future<List<ProjectDraft>> drafts() async =>
      mergeDrafts(_drafts.values.toList(), null);

  @override
  Future<bool> keepDraft(ProjectDraft draft) async {
    _drafts[draft.id] = draft;
    return true;
  }

  @override
  Future<bool> sendDraft(ProjectDraft draft) async => true;

  @override
  Future<void> removeDraft(String id) async => _drafts.remove(id);
}
