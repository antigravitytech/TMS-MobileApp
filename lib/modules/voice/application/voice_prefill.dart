import '../../tasks/domain/task.dart';
import '../domain/voice_match.dart';
import 'voice_handoff.dart';

/// What a voice request fills in on the new task form. Fields left null
/// keep the form's defaults.
typedef VoiceTaskPrefill = ({
  String title,
  String description,
  TaskPriority? priority,
  DateTime? due,
  TaskPerson? assignee,
  TaskType? type,
  (String, String)? place,
});

/// [handoff]'s params matched to the form's [options]: the assignee by name
/// ("me" for the speaker), and the project or team by name, which also sets
/// the task's type. A project or team type nobody named stays standalone,
/// since the form can't create it without a place.
VoiceTaskPrefill voiceTaskPrefill(VoiceHandoff handoff, TaskOptions options) {
  final params = handoff.params;
  String text(String key) => switch (params[key]) {
    final String value => value.trim(),
    _ => '',
  };
  final person = text('assignee');
  final due = DateTime.tryParse(text('due'));
  var type = TaskType.values.where((t) => t.code == params['type']).firstOrNull;
  (String, String)? place;
  if (text('project') case final project when project.isNotEmpty) {
    place = bestVoiceMatch(project, options.projects, (p) => p.$2);
    if (place != null) type = TaskType.project;
  } else if (text('team') case final team when team.isNotEmpty) {
    place = bestVoiceMatch(team, options.teams, (t) => t.$2);
    if (place != null) type = TaskType.team;
  }
  if (place == null && (type == TaskType.project || type == TaskType.team)) {
    type = null;
  }
  return (
    title: text('title'),
    description: text('description'),
    priority: TaskPriority.values
        .where((p) => p.code == params['priority'])
        .firstOrNull,
    due: due == null ? null : DateTime(due.year, due.month, due.day),
    assignee: person.isEmpty
        ? null
        : person.toLowerCase() == 'me'
        ? options.me
        : bestVoiceMatch(person, [
            options.me,
            ...options.people,
          ], (p) => p.name),
    type: type,
    place: place,
  );
}
