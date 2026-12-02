import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';

enum FamilyQuickKind {
  chore(WorkspaceSection.chores, 'workspace_quick_add.chore'),
  school(WorkspaceSection.school, 'family_home.add_school'),
  errand(WorkspaceSection.errands, 'family_home.add_errand'),
  shopping(WorkspaceSection.shopping, 'workspace_quick_add.shopping'),
  bill(WorkspaceSection.bills, 'bills.new'),
  task(WorkspaceSection.tasks, 'workspace_quick_add.new_task');

  const FamilyQuickKind(this.section, this.label);
  final WorkspaceSection section;
  final String label;
  bool get usesPeople =>
      this == chore || this == school || this == errand || this == task;
  bool get needsPerson => usesPeople && this != school;
  bool canAssign(WorkspaceRecord person) => switch (this) {
    school =>
      person.fields['userId'] != null &&
          person.fields['householdRole'] == 'child',
    task => person.fields['userId'] != null,
    _ => true,
  };
  bool get usesMoney => this == bill || this == errand;
  bool get usesDate => this == bill || this == task;
}

const familySchoolKinds = [
  'hw',
  'test',
  'form',
  'pta',
  'buy',
  'event',
  'fees',
  'report',
];

enum FamilyQuickInputError implements Exception {
  title,
  person,
  money,
  points,
  quantity,
  due,
  schoolKind,
}

class FamilyQuickDraft {
  const FamilyQuickDraft({
    required this.kind,
    required this.title,
    this.personId,
    this.number = '',
    this.dueCode = 'today',
    this.date,
    this.schoolKind = 'hw',
    this.store = '',
    this.category = '',
  });

  final FamilyQuickKind kind;
  final String title, number, dueCode, schoolKind, store, category;
  final DateTime? date;
  final String? personId;

  int money() {
    if (number.trim().isEmpty && kind == FamilyQuickKind.errand) return 0;
    final parsed = parseWorkspaceAmount(number);
    if (parsed == null || (kind == FamilyQuickKind.bill && parsed == 0)) {
      throw FamilyQuickInputError.money;
    }
    return parsed;
  }
}

int familyInputPoints(String raw, {int minimum = 0}) {
  final input = raw.trim();
  if (input.isEmpty && minimum == 0) return 0;
  final points = int.tryParse(input, radix: 10);
  if (points == null || points < minimum || points > 2147483647) {
    throw FamilyQuickInputError.points;
  }
  return points;
}
