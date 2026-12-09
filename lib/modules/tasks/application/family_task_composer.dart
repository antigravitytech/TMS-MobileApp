import 'package:material_ui/material_ui.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/task.dart';
import 'tasks_controller.dart';

/// What a family task is; its emoji leads the task title, as on the web.
enum FamilyTaskKind {
  chore('🧹'),
  homework('📚'),
  errand('🛒'),
  reminder('⏰');

  const FamilyTaskKind(this.emoji);
  final String emoji;
}

/// The quick due dates a family task offers.
enum FamilyTaskDay { today, tomorrow, weekend }

class FamilyTaskState {
  const FamilyTaskState({
    required this.today,
    this.kind = FamilyTaskKind.chore,
    this.title = '',
    this.people = const {},
    DateTime? due,
    this.parentChecks = true,
    this.busy = false,
    this.added,
  }) : due = due ?? today;

  final DateTime today, due;
  final FamilyTaskKind kind;
  final String title;

  /// Ids of the people who each get the task.
  final Set<String> people;

  /// Homework only: a parent approves it before it counts as done.
  final bool parentChecks;
  final bool busy;

  /// Who the last task was added for, while the confirmation shows.
  final List<TaskPerson>? added;

  DateTime dayOf(FamilyTaskDay day) => switch (day) {
    FamilyTaskDay.today => today,
    FamilyTaskDay.tomorrow => today.add(const Duration(days: 1)),
    // This weekend: today when it's already the weekend, else Saturday.
    FamilyTaskDay.weekend =>
      today.weekday >= DateTime.saturday
          ? today
          : today.add(Duration(days: DateTime.saturday - today.weekday)),
  };

  /// The preset matching [due], or null for a picked day.
  FamilyTaskDay? get day => FamilyTaskDay.values
      .where((d) => DateUtils.isSameDay(dayOf(d), due))
      .firstOrNull;

  bool get ready => title.trim().length >= 3 && people.isNotEmpty && !busy;

  FamilyTaskState copyWith({
    FamilyTaskKind? kind,
    String? title,
    Set<String>? people,
    DateTime? due,
    bool? parentChecks,
    bool? busy,
    List<TaskPerson>? Function()? added,
  }) => FamilyTaskState(
    today: today,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    people: people ?? this.people,
    due: due ?? this.due,
    parentChecks: parentChecks ?? this.parentChecks,
    busy: busy ?? this.busy,
    added: added == null ? this.added : added(),
  );
}

final familyTaskComposerProvider =
    NotifierProvider.autoDispose<FamilyTaskComposer, FamilyTaskState>(
      FamilyTaskComposer.new,
    );

/// The family "What needs doing?" form: pick a kind, who and when.
class FamilyTaskComposer extends Notifier<FamilyTaskState> {
  @override
  FamilyTaskState build() {
    final now = DateTime.now();
    return FamilyTaskState(today: DateTime(now.year, now.month, now.day));
  }

  void kind(FamilyTaskKind kind) => state = state.copyWith(kind: kind);
  void title(String title) => state = state.copyWith(title: title);
  void due(DateTime day) => state = state.copyWith(due: day);
  void parentChecks(bool value) => state = state.copyWith(parentChecks: value);

  void toggle(String id) => state = state.copyWith(
    people: state.people.contains(id)
        ? ({...state.people}..remove(id))
        : {...state.people, id},
  );

  /// Everyone, or no one when everyone is already picked.
  void everyone(Iterable<String> ids) {
    final all = ids.toSet();
    state = state.copyWith(
      people: state.people.containsAll(all) ? const {} : all,
    );
  }

  /// Clears the form for another task, keeping the kind and day.
  void another() =>
      state = state.copyWith(title: '', people: const {}, added: () => null);

  /// Adds one task per picked person. Returns the failure, or null once the
  /// confirmation is showing. [homeworkNote] describes a checked homework.
  Future<Object?> submit(
    List<TaskPerson> people, {
    required String homeworkNote,
  }) async {
    final chosen = [
      for (final person in people)
        if (state.people.contains(person.id)) person,
    ];
    if (!state.ready || chosen.isEmpty) return null;
    final draft = state;
    final homework = draft.kind == FamilyTaskKind.homework;
    state = state.copyWith(busy: true);
    try {
      await ref.read(createTaskProvider)(
        TaskDraft(
          title: '${draft.kind.emoji} ${draft.title.trim()}',
          description: homework && draft.parentChecks ? homeworkNote : '',
          type: TaskType.standalone,
          assignee: chosen.first,
          coAssignees: chosen.skip(1).toList(),
          start: draft.today,
          due: draft.due,
          priority: homework ? TaskPriority.high : TaskPriority.medium,
          confidential: false,
        ),
      );
      if (ref.mounted) {
        state = state.copyWith(busy: false, added: () => chosen);
      }
      return null;
    } catch (error) {
      if (ref.mounted) state = state.copyWith(busy: false);
      return error;
    }
  }
}
