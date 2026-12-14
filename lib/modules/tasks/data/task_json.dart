part of 'tasks_repository.dart';

/// A `TaskRead` from the API, for screens that already hold task JSON.
TaskItem taskItemFromJson(
  Map<String, dynamic> t, {
  Set<TaskScope> scopes = const {TaskScope.all},
}) {
  final permissions = t['permissions'] as _Json? ?? const {};
  final project =
      (t['project'] as _Json?)?['name'] ?? (t['team'] as _Json?)?['name'];
  return TaskItem(
    id: t['id'] as String,
    reference: t['reference'] as String? ?? '',
    title: t['title'] as String,
    description: t['description'] as String? ?? '',
    status: TaskStatus.parse(t['status'] as String),
    priority: TaskPriority.parse(t['priority'] as String),
    type: TaskType.parse(t['type'] as String),
    project: project is String ? project : '',
    confidential: t['visibility'] == 'confidential',
    assignee: LiveTasksRepository._person(t['assignee']),
    assigner: LiveTasksRepository._person(t['assigner']),
    approver: LiveTasksRepository._person(t['approver']),
    due: LiveTasksRepository._date(t['due_date']),
    originalDue: LiveTasksRepository._date(t['original_due_date']),
    completedAt: LiveTasksRepository._date(t['completed_at'])?.toLocal(),
    createdAt: LiveTasksRepository._date(t['created_at'])?.toLocal(),
    submittedAt: LiveTasksRepository._date(t['submitted_at'])?.toLocal(),
    round: t['submission_round'] as int? ?? 0,
    fileCount: t['attachment_count'] as int? ?? 0,
    scopes: scopes,
    permissions: TaskPermissions(
      canStart: permissions['can_start'] == true,
      canSubmit: permissions['can_submit'] == true,
      canComplete: permissions['can_complete'] == true,
      canComment: permissions['can_comment'] != false,
      canUpload: permissions['can_upload'] != false,
      canEdit: permissions['can_edit'] == true,
      canDelete: permissions['can_delete'] == true,
      canChangeDue: permissions['can_change_due_date'] == true,
      canClose: permissions['can_close'] == true,
      canToggleChecklist: permissions['can_toggle_checklist'] != false,
    ),
  );
}
