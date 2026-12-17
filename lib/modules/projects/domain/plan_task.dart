part of 'plan_items.dart';

/// What stops a blocked task, who can help and when to check again.
class TaskBlocker {
  TaskBlocker({
    required this.reason,
    this.help = '',
    this.owner = '',
    this.check,
    this.releaseBlocking = false,
    Json? rest,
  }) : rest = rest ?? {};

  static TaskBlocker? fromJson(Object? v) {
    if (v is String && v.isNotEmpty) return TaskBlocker(reason: v);
    if (v is! Map || v.isEmpty) return null;
    final b = jsonObject(v);
    return TaskBlocker(
      reason: jsonText(b['reason']),
      help: jsonText(b['help']),
      owner: jsonText(b['owner']),
      check: parseDay(b['check']),
      releaseBlocking: b['release_blocking'] == true,
      rest: b,
    );
  }

  final String reason, help, owner;
  final DateTime? check;
  final bool releaseBlocking;
  final Json rest;

  Json toJson() => {
    ...rest,
    'reason': reason,
    'help': help,
    'owner': owner,
    'check': isoOrNull(check),
    'release_blocking': releaseBlocking,
  };
}

/// A link to a task that must finish first. Only finish-to-start (`FS`)
/// links can be scheduled.
typedef TaskLink = ({String id, String type, int lag});

TaskLink waitFor(String id, {int lag = 0}) => (id: id, type: 'FS', lag: lag);

class ChecklistItem {
  ChecklistItem(this.text, {this.done = false});
  final String text;
  bool done;
  Json toJson() => {'text': text, 'done': done};
}

typedef TaskComment = ({String who, String at, String text});

/// A manager's leave to start before the work a task waits for is done.
typedef EarlyStart = ({String by, String at, String reason});

class PlanTask {
  PlanTask({
    required this.id,
    required this.title,
    required this.deliverable,
    required this.owner,
    required this.start,
    this.duration = 1,
    this.state = PlanTaskState.todo,
    this.effort,
    this.blocker,
    this.earlyStart,
    this.parent,
    this.taskId,
    this.due,
    List<TaskLink>? deps,
    List<ChecklistItem>? checklist,
    List<TaskComment>? comments,
    List<PlanNote>? history,
    Json? rest,
  }) : deps = deps ?? [],
       checklist = checklist ?? [],
       comments = comments ?? [],
       history = history ?? [],
       rest = rest ?? {};

  factory PlanTask.fromJson(Json t, {required DateTime planStart}) {
    final at = isoDay(planStart);
    final early = jsonObject(t['early_start']);
    return PlanTask(
      id: jsonText(t['id']),
      title: jsonText(t['title']),
      deliverable: jsonText(t['deliverable']),
      owner: jsonText(t['owner']),
      start: parseDay(t['start']) ?? planStart,
      duration: switch (jsonNumber(t['duration'])?.toInt()) {
        final n? when n > 0 => n,
        _ => 1,
      },
      state: PlanTaskState.parse(t['state']),
      effort: jsonNumber(t['effort'])?.toDouble(),
      blocker: TaskBlocker.fromJson(t['blocker']),
      earlyStart: early.isEmpty
          ? null
          : (
              by: jsonText(early['by']),
              at: jsonText(early['at'], at),
              reason: jsonText(early['reason']),
            ),
      parent: jsonMaybe(t['parent']),
      taskId: jsonMaybe(t['task_id']),
      due: parseDay(t['due']),
      deps: [
        for (final d in jsonRows(t['deps']))
          (
            id: jsonText(d['id']),
            type: jsonText(d['type'], 'FS'),
            lag: jsonNumber(d['lag'])?.toInt() ?? 0,
          ),
      ],
      checklist: [
        for (final c in jsonRows(t['checklist']))
          ChecklistItem(jsonText(c['text']), done: c['done'] == true),
      ],
      comments: [
        for (final c in jsonRows(t['comments']))
          (
            who: jsonText(c['who']),
            at: jsonText(c['at'], at),
            text: jsonText(c['text']),
          ),
      ],
      history: [
        for (final h in jsonRows(t['history'])) PlanNote.fromJson(h, at),
      ],
      rest: t,
    );
  }

  final String id;
  String title, deliverable, owner;

  /// Before its dependencies and today are taken into account; the
  /// schedule works out when it really runs.
  DateTime start;

  /// Working days.
  int duration;
  PlanTaskState state;

  /// Hours of work, spread over the task's working days.
  double? effort;
  TaskBlocker? blocker;
  EarlyStart? earlyStart;

  /// The task this one is a part of, if any.
  final String? parent;

  /// The real task this plan row created, which task screens open by id.
  /// Rows saved before plans kept it have none.
  final String? taskId;

  /// The finish last saved with the plan, used when it can't be scheduled.
  final DateTime? due;
  List<TaskLink> deps;
  final List<ChecklistItem> checklist;
  final List<TaskComment> comments;
  final List<PlanNote> history;
  final Json rest;

  bool get open =>
      state != PlanTaskState.done && state != PlanTaskState.cancelled;

  void note(String text) => history.add(PlanNote.today(text));

  /// The fields a task's own owner may change without edit rights.
  Json ownFields() => {
    'state': state.name,
    'blocker': blocker?.toJson(),
    'checklist': [for (final c in checklist) c.toJson()],
    'comments': [
      for (final c in comments) {'who': c.who, 'at': c.at, 'text': c.text},
    ],
    'history': [for (final h in history) h.toJson()],
  };

  Json toJson() =>
      {
          ...rest,
          'id': id,
          'title': title,
          'deliverable': deliverable,
          'owner': owner,
          'duration': duration,
          'effort': effort,
          'start': isoDay(start),
          'deps': [
            for (final d in deps) {'id': d.id, 'type': d.type, 'lag': d.lag},
          ],
          ...ownFields(),
        }
        ..put('early_start', switch (earlyStart) {
          final e? => {'by': e.by, 'at': e.at, 'reason': e.reason},
          null => null,
        })
        ..put('parent', parent);
}
