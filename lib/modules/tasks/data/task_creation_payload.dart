part of 'tasks_repository.dart';

_Json _taskCreationPayload(TaskDraft draft) => {
  'title': draft.title.trim(),
  if (draft.description.trim().isNotEmpty)
    'description': draft.description.trim(),
  'type': draft.type.code,
  'assignee_ids': [for (final person in draft.assignees) person.id],
  'priority': draft.priority.code,
  'visibility': draft.confidential ? 'confidential' : 'public',
  if (draft.start case final start?)
    'start_date': DateFormat('yyyy-MM-dd').format(start),
  'due_date': DateFormat('yyyy-MM-dd').format(draft.due),
  if (draft.type == TaskType.project) 'project_id': draft.projectId,
  if (draft.type == TaskType.team) 'team_id': draft.teamId,
  if (draft.imageIds.isNotEmpty) 'file_ids': draft.imageIds,
  // The prototype's recurring option is "every weekday by 5:00 pm".
  if (draft.type == TaskType.recurring) ...{
    'repeat_frequency': 'weekdays',
    'due_time': '17:00',
  },
};

Future<FormData> _taskCreationForm(
  _Json payload,
  List<PickedFile> files,
) async {
  final form = FormData();
  form.fields.add(MapEntry('payload', jsonEncode(payload)));
  for (final file in files) {
    form.files.add(
      MapEntry(
        'files',
        await MultipartFile.fromFile(file.path, filename: file.name),
      ),
    );
  }
  return form;
}
