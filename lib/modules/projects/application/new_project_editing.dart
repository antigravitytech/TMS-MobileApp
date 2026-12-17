part of 'new_project_controller.dart';

/// The team and who confirms the work.
extension NewProjectTeam on NewProjectController {
  /// Who from the workspace is on the team. The owner always is.
  void setTeam(List<String> ids) => change(
    (d) => d.copyWith(
      team: [
        for (final m in d.team)
          if (m.id == d.owner || ids.contains(m.id)) m,
        for (final id in ids)
          if (!d.teamIds.contains(id)) (id: id, role: 'member', title: ''),
      ],
    ),
  );

  /// Invites [emails] as [role]. Someone already in the workspace, by
  /// [known] address, goes straight on the team instead.
  void invite(List<String> emails, String role, Map<String, String> known) =>
      change(
        (d) => d.copyWith(
          team: [
            ...d.team,
            for (final id in {for (final e in emails) ?known[e]})
              if (!d.teamIds.contains(id)) (id: id, role: role, title: ''),
          ],
          invites: [
            ...d.invites,
            for (final e in emails)
              if (known[e] == null && !d.invites.any((i) => i.email == e))
                (email: e, role: role),
          ],
        ),
      );

  void _member(String id, DraftPerson Function(DraftPerson m) to) => change(
    (d) => d.copyWith(team: [for (final m in d.team) m.id == id ? to(m) : m]),
  );

  void setRole(String id, String role) =>
      _member(id, (m) => (id: m.id, role: role, title: m.title));
  void setTitle(String id, String title) =>
      _member(id, (m) => (id: m.id, role: m.role, title: title));

  /// The old owner stays on as a project manager.
  void makeOwner(String id) => change(
    (d) => d.copyWith(
      owner: id,
      team: [
        for (final m in d.team)
          m.id == d.owner || m.id == id
              ? (id: m.id, role: 'project_manager', title: m.title)
              : m,
      ],
    ),
  );

  void removeMember(String id) => change(
    (d) => d.copyWith(
      team: [
        for (final m in d.team)
          if (m.id != id || id == d.owner) m,
      ],
    ),
  );

  void setInviteRole(String email, String role) => change(
    (d) => d.copyWith(
      invites: [
        for (final i in d.invites)
          i.email == email ? (email: email, role: role) : i,
      ],
    ),
  );

  void removeInvite(String email) => change(
    (d) => d.copyWith(
      invites: [
        for (final i in d.invites)
          if (i.email != email) i,
      ],
    ),
  );
}

/// The work plan.
extension NewProjectWork on NewProjectController {
  /// Starts from [template], or from nothing.
  void pick(ProjectTemplate? template) => change(
    (d) => d.copyWith(base: () => template, plan: () => template?.toEdit()),
  );

  void startFromList(List<TemplateDeliverable> list) => change(
    (d) => d.copyWith(base: () => null, plan: () => planFromList(list)),
  );

  void edit(ProjectTemplate Function(ProjectTemplate p) to) {
    final plan = current.plan;
    if (plan != null) change((d) => d.copyWith(plan: () => to(plan)));
  }

  /// The plan was saved as [template], or updated it.
  void keptAs(ProjectTemplate template) => change(
    (d) => d.copyWith(
      base: () => template,
      plan: () => d.plan?.copyWith(
        id: template.id,
        key: template.key,
        name: template.name,
        custom: true,
      ),
    ),
  );

  void _deliverables(
    List<TemplateDeliverable> Function(List<TemplateDeliverable> list) to,
  ) => edit((p) => p.copyWith(deliverables: to(p.deliverables)));

  void updateDeliverable(
    String key,
    TemplateDeliverable Function(TemplateDeliverable d) to,
  ) =>
      _deliverables((list) => [for (final d in list) d.key == key ? to(d) : d]);

  /// Adds an empty deliverable that waits for the last one.
  void addDeliverable() => _deliverables((list) {
    final last = list.lastOrNull;
    return [
      ...list,
      newTemplateDeliverable(
        after: [if (last != null) last.key],
        phase: last?.phase,
      ),
    ];
  });

  /// Adds [added] after the work already there.
  void addList(List<TemplateDeliverable> added) => _deliverables(
    (list) => [
      ...list,
      for (final (i, d) in added.indexed)
        i == 0 && list.isNotEmpty ? d.copyWith(after: [list.last.key]) : d,
    ],
  );

  void removeDeliverable(String key) => _deliverables(
    (list) => list.length < 2
        ? list
        : relink(list, [
            for (final d in list)
              if (d.key != key) d,
          ]),
  );

  void moveDeliverable(int from, int to) => _deliverables((list) {
    if (to < 0 || to >= list.length) return list;
    final next = [...list];
    next.insert(to, next.removeAt(from));
    return relink(list, next);
  });

  /// Copies a deliverable below itself, without its milestone.
  void duplicateDeliverable(int at, String name) => _deliverables((list) {
    final d = list[at];
    return relink(list, [
      ...list.take(at + 1),
      d.copyWith(
        key: newPlanId('k'),
        name: name,
        milestone: () => null,
        tasks: [for (final t in d.tasks) t.copyWith(uid: newPlanId('k'))],
      ),
      ...list.skip(at + 1),
    ]);
  });

  void _tasks(
    String key,
    List<TemplateTask> Function(TemplateDeliverable d) to,
  ) => updateDeliverable(
    key,
    (d) => d.copyWith(tasks: reorderTasks(d.tasks, to(d))),
  );

  /// Adds an empty task at [at], given to [owner]; returns its key.
  String addTask(String key, int at, {String? owner}) {
    final task = newTemplateTask().copyWith(owner: () => owner);
    _tasks(key, (d) {
      final together = flowOf(d) == TaskFlow.together && d.tasks.length > 1;
      return [
        ...d.tasks.take(at),
        together ? task.copyWith(deps: () => const []) : task,
        ...d.tasks.skip(at),
      ];
    });
    return task.uid;
  }

  void removeTask(String key, String uid) => _tasks(
    key,
    (d) => d.tasks.length < 2
        ? d.tasks
        : [
            for (final t in d.tasks)
              if (t.uid != uid) t,
          ],
  );

  void moveTask(String key, int from, int to) => _tasks(key, (d) {
    if (to < 0 || to >= d.tasks.length) return d.tasks;
    final next = [...d.tasks];
    next.insert(to, next.removeAt(from));
    return next;
  });

  void updateTask(
    String key,
    String uid,
    TemplateTask Function(TemplateTask t) to,
  ) => updateDeliverable(
    key,
    (d) =>
        d.copyWith(tasks: [for (final t in d.tasks) t.uid == uid ? to(t) : t]),
  );

  /// Between 1 and 250 days; the hours follow at the same pace.
  void setDays(String key, String uid, int days) => updateTask(key, uid, (t) {
    final to = days.clamp(1, 250);
    return t.copyWith(
      duration: to,
      effort: t.duration < 1 ? t.effort : (t.effort / t.duration * to).round(),
    );
  });

  /// One after another, or all at the same time.
  void setFlow(String key, {required bool together}) => updateDeliverable(
    key,
    (d) => d.copyWith(
      tasks: [
        for (final t in d.tasks)
          t.copyWith(deps: () => together ? const [] : null),
      ],
    ),
  );

  void toggleAfter(String key, String other) => updateDeliverable(
    key,
    (d) => d.copyWith(
      after: [
        for (final a in d.after)
          if (a != other) a,
        if (!d.after.contains(other)) other,
      ],
    ),
  );

  void shareOut() => edit((p) => p.shareOut(current.workers));

  void toggleAutomation(String rule) => edit(
    (p) => p.copyWith(
      automations: [
        for (final a in p.automations)
          if (a != rule) a,
        if (!p.automations.contains(rule)) rule,
      ],
    ),
  );

  void addRisk() =>
      edit((p) => p.copyWith(risks: [...p.risks, const TemplateRisk('', '')]));
  void updateRisk(int at, TemplateRisk risk) => edit(
    (p) => p.copyWith(
      risks: [for (final (i, r) in p.risks.indexed) i == at ? risk : r],
    ),
  );
  void removeRisk(int at) => edit(
    (p) => p.copyWith(
      risks: [
        for (final (i, r) in p.risks.indexed)
          if (i != at) r,
      ],
    ),
  );
  void setBudget(double? to) =>
      edit((p) => p.copyWith(budget: () => to == null || to < 0 ? null : to));
}

/// How many automations [mode] offers.
int automationsIn(String mode) =>
    projectAutomations.where((a) => automationAllowed(a.$1, mode)).length;
