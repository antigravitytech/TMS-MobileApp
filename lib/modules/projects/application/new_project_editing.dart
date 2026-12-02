import '../domain/project_templates.dart';
import 'new_project_controller.dart';

var _keys = 0;
String _newKey() =>
    'd${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_keys++}';

/// Changes to the template being customised on the wizard's third step.
extension NewProjectEditing on NewProjectController {
  void _deliverables(
    List<TemplateDeliverable> Function(List<TemplateDeliverable>) change,
  ) => edit((t) => t.copyWith(deliverables: change([...t.deliverables])));

  void updateDeliverable(
    String key,
    TemplateDeliverable Function(TemplateDeliverable d) change,
  ) => _deliverables(
    (list) => [for (final d in list) d.key == key ? change(d) : d],
  );

  /// Adds an empty deliverable after the last, waiting for it; returns its
  /// key so the screen can open it.
  String addDeliverable() {
    final key = _newKey();
    edit((t) {
      final last = t.deliverables.lastOrNull;
      return t.copyWith(
        deliverables: [
          ...t.deliverables,
          TemplateDeliverable(
            key: key,
            name: '',
            phase: last?.phase,
            role: t.roles.firstOrNull ?? 'Owner',
            after: last == null ? const [] : [last.key],
            accept: '',
            tasks: const [TemplateTask('', 2, 8)],
          ),
        ],
      );
    });
    return key;
  }

  /// Removes a deliverable and anything waiting on it stops waiting.
  void removeDeliverable(String key) => _deliverables(
    (list) => [
      for (final d in list)
        if (d.key != key)
          d.copyWith(
            after: [
              for (final a in d.after)
                if (a != key) a,
            ],
          ),
    ],
  );

  void moveDeliverable(int index, int by) => _deliverables((list) {
    final to = index + by;
    if (to < 0 || to >= list.length) return list;
    final d = list.removeAt(index);
    return list..insert(to, d);
  });

  /// Copies a deliverable below itself, without its milestone.
  String duplicateDeliverable(int index, String Function(String) copyName) {
    final key = _newKey();
    _deliverables((list) {
      final d = list[index];
      return list..insert(
        index + 1,
        d.copyWith(key: key, name: copyName(d.name), milestone: () => null),
      );
    });
    return key;
  }

  void toggleAfter(String key, String other) => updateDeliverable(
    key,
    (d) => d.copyWith(
      after: d.after.contains(other)
          ? [
              for (final a in d.after)
                if (a != other) a,
            ]
          : [...d.after, other],
    ),
  );

  void addTask(String key) => updateDeliverable(
    key,
    (d) => d.copyWith(tasks: [...d.tasks, const TemplateTask('', 1, 4)]),
  );

  void removeTask(String key, int index) => updateDeliverable(
    key,
    (d) => d.copyWith(tasks: [...d.tasks]..removeAt(index)),
  );

  void updateTask(
    String key,
    int index,
    TemplateTask Function(TemplateTask t) change,
  ) => updateDeliverable(
    key,
    (d) => d.copyWith(
      tasks: [for (final (i, t) in d.tasks.indexed) i == index ? change(t) : t],
    ),
  );

  void addRole(String name) =>
      edit((t) => t.copyWith(roles: [...t.roles, name]));

  /// Removes a role; its deliverables go to the first role left.
  void removeRole(String role) => edit((t) {
    final roles = [
      for (final r in t.roles)
        if (r != role) r,
    ];
    final fallback = roles.firstOrNull ?? 'Owner';
    return t.copyWith(
      roles: roles,
      deliverables: [
        for (final d in t.deliverables)
          d.role == role ? d.copyWith(role: fallback) : d,
      ],
    );
  });

  void addRisk() =>
      edit((t) => t.copyWith(risks: [...t.risks, const TemplateRisk('', '')]));

  void updateRisk(int index, TemplateRisk risk) => edit(
    (t) => t.copyWith(
      risks: [for (final (i, r) in t.risks.indexed) i == index ? risk : r],
    ),
  );

  void removeRisk(int index) =>
      edit((t) => t.copyWith(risks: [...t.risks]..removeAt(index)));

  void toggleAutomation(String code) => edit(
    (t) => t.copyWith(
      automations: t.automations.contains(code)
          ? [
              for (final a in t.automations)
                if (a != code) a,
            ]
          : [...t.automations, code],
    ),
  );
}
