import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../bills/application/bills_list.dart';
import '../../bills/data/bills_repository.dart';
import '../../chores/application/chores_board.dart';
import '../../chores/data/chores_repository.dart';
import '../../chores/domain/chores_board.dart';
import '../../home/application/live_home.dart';
import '../../school/application/school_controller.dart';
import '../../school/data/school_repository.dart';
import '../../shopping/application/shopping_list.dart';
import '../../shopping/data/shopping_repository.dart';
import '../../shopping/domain/shopping_item_details.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../tasks/domain/task.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/family_home_api.dart';
import '../data/family_home_records.dart';
import '../data/family_home_view.dart';
import '../data/kid_home_data.dart';
import 'family_quick_add.dart';
import 'family_space.dart';

final familyHomeActionsProvider = NotifierProvider.autoDispose
    .family<FamilyHomeActions, bool, AccountWorkspace>(FamilyHomeActions.new);

class FamilyHomeActions extends Notifier<bool> {
  FamilyHomeActions(this.workspace);
  final AccountWorkspace workspace;
  String get _id => workspace.id;

  @override
  bool build() => false;

  LiveDashboard _dashboard() {
    final dashboard = ref.read(liveHomeProvider(workspace));
    final current = dashboard.asData?.value;
    if (current == null ||
        dashboard.isLoading ||
        ref.read(activeLiveWorkspaceProvider)?.id != _id ||
        ref.read(accountSessionProvider) == null ||
        familyHomeRole(current.data) != FamilyHomeRole.parent) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return current;
  }

  List<WorkspaceRecord> _people(LiveDashboard dashboard) =>
      familyHouseholdRecords(
        ref.read(familyHomeMembersProvider(_id)).value ?? const [],
        dashboard.data.object('workspace'),
      );

  FamilyHomeView _view() {
    final current = _dashboard();
    return FamilyHomeView(current.data, current.space!, DateTime.now());
  }

  Future<void> checkSchool(String id) async {
    final item = _view().reviews.where((item) => item.id == id).firstOrNull;
    if (item == null) throw const AccountFailure(NetworkFailureType.conflict);
    await _write(
      () => ref.read(schoolRepositoryProvider).review(_id, item, approve: true),
      () => ref.invalidate(schoolControllerProvider(_id)),
    );
  }

  Future<void> settleErrand(String id) async {
    if (!_view().errands.any(
      (row) => row.id == id && !row.flagged && row.amount > row.paid,
    )) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    await _family(familyChangeReceived(id));
  }

  Future<void> decideVisitor(String id, {required bool allow}) async {
    if (_view().visitor?.id != id) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    await _family(familyVisitorDecision(id, allow: allow));
  }

  Future<void> award(String personId, String input) async {
    final people = _people(_dashboard());
    final user = people
        .where((p) => p.id == personId)
        .firstOrNull
        ?.fields['userId'];
    if (user == null) throw FamilyQuickInputError.person;
    final points = familyInputPoints(input, minimum: 1);
    await _family(familyAwardPoints(user, points));
    if (ref.mounted) ref.invalidate(choresBoardProvider(_id));
  }

  Future<bool> payBill(String id, int amount) async {
    try {
      final bill = _view().billsDue.where((bill) => bill.id == id).firstOrNull;
      if (bill == null || amount <= 0 || amount > bill.outstanding) {
        return false;
      }
      await _write(
        () => ref.read(billsRepositoryProvider).pay(_id, bill, amount),
        () => ref.invalidate(billsListProvider(_id)),
      );
      return true;
    } on AccountFailure {
      return false;
    }
  }

  Future<void> create(FamilyQuickDraft draft) async {
    final dashboard = _dashboard();
    final title = draft.title.trim();
    if (title.isEmpty) throw FamilyQuickInputError.title;
    final kind = draft.kind;
    final person = draft.personId == null
        ? null
        : _people(dashboard).where((p) => p.id == draft.personId).firstOrNull;
    final user = person?.fields['userId'];
    if ((kind.needsPerson || draft.personId != null) &&
        (person == null || !kind.canAssign(person))) {
      throw FamilyQuickInputError.person;
    }
    switch (kind) {
      case FamilyQuickKind.chore:
        final points = familyInputPoints(draft.number);
        final ChorePerson who = ChorePerson(
          person!.title,
          userId: user,
          kid: person.fields['householdRole'] == 'child',
          earns: user != null,
        );
        await _write(
          () => ref.read(choresRepositoryProvider).add(_id, (
            title: title,
            who: who,
            due: choreDueDate(draft.dueCode, DateTime.now()),
            points: points,
            note: '',
          )),
          () => ref.invalidate(choresBoardProvider(_id)),
        );
      case FamilyQuickKind.school:
        if (!familySchoolKinds.contains(draft.schoolKind)) {
          throw FamilyQuickInputError.schoolKind;
        }
        await _write(
          () => ref
              .read(schoolRepositoryProvider)
              .add(
                _id,
                SchoolDraft(
                  type: draft.schoolKind,
                  title: title,
                  child: person == null
                      ? null
                      : (name: person.title, id: user, photo: null),
                  due: draft.date,
                ),
              ),
          () => ref.invalidate(schoolControllerProvider(_id)),
        );
      case FamilyQuickKind.errand:
        await _family(familyAddErrand(person!.title, title, draft.money()));
      case FamilyQuickKind.shopping:
        final ShoppingItemDetails details;
        try {
          details = ShoppingItemDetails.fromInput(draft.number, draft.category);
        } on ShoppingInputError {
          throw FamilyQuickInputError.quantity;
        }
        await _write(
          () => ref
              .read(shoppingRepositoryProvider)
              .add(_id, title, draft.store.trim(), details),
          () => ref.invalidate(shoppingListProvider(_id)),
        );
      case FamilyQuickKind.bill:
        final amount = draft.money();
        await _write(
          () => ref.read(billsRepositoryProvider).add(_id, (
            name: title,
            amount: amount,
            paid: 0,
            due: draft.date,
            note: '',
          )),
          () => ref.invalidate(billsListProvider(_id)),
        );
      case FamilyQuickKind.task:
        final now = DateTime.now();
        final due = draft.date ?? DateTime(now.year, now.month, now.day + 3);
        if (due.isBefore(DateTime(now.year, now.month, now.day))) {
          throw FamilyQuickInputError.due;
        }
        await _write(
          () => ref
              .read(tasksRepositoryProvider)
              .create(
                TaskDraft(
                  title: title,
                  description: '',
                  type: TaskType.standalone,
                  assignee: TaskPerson(user!, person!.title),
                  due: due,
                  priority: TaskPriority.medium,
                  confidential: true,
                ),
              ),
          () => ref.invalidate(tasksListProvider),
        );
    }
  }

  Future<void> _family(Map<String, Object?> payload) => _write(
    () => postFamilyAction(
      ref.read(networkCallsRepositoryProvider),
      _id,
      payload,
    ),
    () => ref.invalidate(familySpaceProvider(_id)),
  );

  Future<void> _write(
    Future<Object?> Function() save,
    void Function() after,
  ) async {
    if (state) throw const AccountFailure(NetworkFailureType.conflict);
    final user = ref.read(accountSessionProvider)?.id;
    state = true;
    try {
      await guardSession(ref, save);
      if (ref.mounted &&
          ref.read(accountSessionProvider)?.id == user &&
          ref.read(activeLiveWorkspaceProvider)?.id == _id) {
        after();
        await ref
            .refresh(liveHomeProvider(workspace).future)
            .then<void>((_) {}, onError: (Object _, StackTrace _) {});
      }
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
