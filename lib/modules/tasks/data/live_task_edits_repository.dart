part of 'tasks_repository.dart';

/// [TaskEditsRepository] over the `/task` API.
class LiveTaskEditsRepository implements TaskEditsRepository {
  const LiveTaskEditsRepository(this._tasks);

  final LiveTasksRepository _tasks;

  NetworkCallsRepository get _network => _tasks._network;
  String _id(TaskItem task) => Uri.encodeComponent(task.id);

  Future<_Json> _send(Future<ApiResponse<_Json>> request) async =>
      accountPayload(await request);

  Future<TaskItem> _task(
    TaskItem was,
    Future<ApiResponse<_Json>> request,
  ) async {
    final body = await _send(request);
    return LiveTasksRepository._parse(
      () => taskItemFromJson(body, scopes: was.scopes),
    );
  }

  static String? _blankToNull(String text) =>
      text.trim().isEmpty ? null : text.trim();

  @override
  Future<TaskDetail> detail(TaskItem task) async {
    final body = await _send(
      _network.get<_Json>('/task/get-task/${_id(task)}/'),
    );
    return LiveTasksRepository._parse(
      () => TaskDetail(
        task: taskItemFromJson(body, scopes: task.scopes),
        checklist: [
          for (final c
              in (body['checklist'] as List? ?? const []).cast<_Json>())
            TaskChecklistItem(
              id: c['id'] as String,
              text: c['text'] as String? ?? '',
              done: c['is_done'] == true,
              position: (c['position'] as num?)?.toInt() ?? 0,
            ),
        ]..sort((a, b) => a.position.compareTo(b.position)),
        watchers: [
          for (final w in (body['watchers'] as List? ?? const []))
            ?LiveTasksRepository._person(w),
        ],
        visibleTo: [
          for (final v in (body['visible_to'] as List? ?? const []))
            ?LiveTasksRepository._person(v),
        ],
      ),
    );
  }

  @override
  Future<TaskItem> update(
    TaskItem task, {
    String? title,
    String? description,
    TaskPriority? priority,
  }) => _task(
    task,
    _network.put<_Json>(
      '/task/update-task/${_id(task)}/',
      data: {
        if (title != null) 'title': title.trim(),
        if (description != null) 'description': _blankToNull(description),
        if (priority != null) 'priority': priority.code,
      },
    ),
  );

  @override
  Future<TaskItem> setVisibility(
    TaskItem task, {
    required bool confidential,
    List<String> viewers = const [],
  }) => _task(
    task,
    _network.put<_Json>(
      '/task/update-task/${_id(task)}/',
      data: {
        'visibility': confidential ? 'confidential' : 'public',
        'visible_to': confidential ? viewers : <String>[],
      },
    ),
  );

  @override
  Future<TaskItem> changeDue(TaskItem task, DateTime due, String reason) =>
      _task(
        task,
        _network.post<_Json>(
          '/task/change-due-date/${_id(task)}/',
          data: {
            'due_date': DateFormat('yyyy-MM-dd').format(due),
            'reason': reason.trim(),
          },
        ),
      );

  @override
  Future<TaskItem> close(TaskItem task, String reason) => _task(
    task,
    _network.post<_Json>(
      '/task/close-task/${_id(task)}/',
      data: {'reason': _blankToNull(reason)},
    ),
  );

  @override
  Future<TaskItem> reopen(TaskItem task, String reason) => _task(
    task,
    _network.post<_Json>(
      '/task/reopen-task/${_id(task)}/',
      data: {'reason': _blankToNull(reason)},
    ),
  );

  @override
  Future<TaskItem> duplicate(TaskItem task) =>
      _task(task, _network.post<_Json>('/task/duplicate-task/${_id(task)}/'));

  @override
  Future<void> delete(TaskItem task) =>
      _send(_network.delete<_Json>('/task/delete-task/${_id(task)}/'));

  @override
  Future<TaskChecklistItem> addChecklistItem(
    TaskItem task,
    String text,
    int position,
  ) async {
    final body = await _send(
      _network.post<_Json>(
        '/task/add-checklist-item/${_id(task)}/',
        data: {'text': text.trim(), 'position': position},
      ),
    );
    return LiveTasksRepository._parse(
      () => TaskChecklistItem(
        id: body['id'] as String,
        text: body['text'] as String? ?? text.trim(),
        done: body['is_done'] == true,
        position: (body['position'] as num?)?.toInt() ?? position,
      ),
    );
  }

  @override
  Future<void> setChecklistItem(TaskItem task, TaskChecklistItem item) => _send(
    _network.put<_Json>(
      '/task/update-checklist-item/${_id(task)}/${Uri.encodeComponent(item.id)}/',
      data: {
        'text': item.text,
        'is_done': item.done,
        'position': item.position,
      },
    ),
  );

  @override
  Future<void> deleteChecklistItem(
    TaskItem task,
    TaskChecklistItem item,
  ) => _send(
    _network.delete<_Json>(
      '/task/delete-checklist-item/${_id(task)}/${Uri.encodeComponent(item.id)}/',
    ),
  );

  @override
  Future<void> toggleLike(TaskItem task, TaskComment comment) => _send(
    _network.post<_Json>(
      '/task/toggle-comment-like/${_id(task)}/${Uri.encodeComponent(comment.id)}/',
    ),
  );

  @override
  Future<void> deleteComment(TaskItem task, TaskComment comment) => _send(
    _network.delete<_Json>(
      '/task/delete-comment/${_id(task)}/${Uri.encodeComponent(comment.id)}/',
    ),
  );

  @override
  Future<void> deleteFile(TaskItem task, TaskFile file) => _send(
    _network.delete<_Json>(
      '/task/delete-attachment/${_id(task)}/${Uri.encodeComponent(file.id)}/',
    ),
  );

  @override
  Future<void> requestAccess(String taskId) => _send(
    _network.post<_Json>(
      '/task/request-access/${Uri.encodeComponent(taskId)}/',
    ),
  );
}
