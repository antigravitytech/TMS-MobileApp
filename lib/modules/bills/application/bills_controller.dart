import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/bills_repository.dart';
import 'bills_list.dart';

enum BillFilter { all, open, paid }

enum BillShare { full, half, fixed }

/// The prototype's fixed part-payment, in kobo (₦50,000).
const billFixedShare = 5000000;
const billMethods = ['transfer', 'cash', 'card'];

extension BillRecord on WorkspaceRecord {
  bool get settled => amount > 0 && paid >= amount;
  String get billName => fields['billName'] ?? title;

  DateTime? get dueOn => date ?? DateTime.tryParse(fields['dueOn'] ?? '');

  /// Kobo a [share] of the balance comes to.
  int share(BillShare share) => switch (share) {
    BillShare.full => outstanding,
    BillShare.half => (outstanding / 2).round(),
    BillShare.fixed =>
      outstanding < billFixedShare ? outstanding : billFixedShare,
  };
}

/// What happened when a bill was added, for the sheet's feedback.
enum BillAddOutcome { added, invalid, failed }

class BillsSummary {
  const BillsSummary(this.bills, this.total, this.paid, this.dueThisWeek);
  final List<WorkspaceRecord> bills;
  final int total, paid, dueThisWeek;
  int get outstanding => total - paid;
}

final billsSummaryProvider = Provider.autoDispose.family<BillsSummary, String>((
  ref,
  id,
) {
  final bills = [
    for (final r
        in ref.watch(billsListProvider(id)).value ?? const <WorkspaceRecord>[])
      if (r.amount > 0) r,
  ];
  final today = DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  final end = start.add(const Duration(days: 7));
  return BillsSummary(
    bills,
    bills.fold(0, (s, b) => s + b.amount),
    bills.fold(0, (s, b) => s + b.paid.clamp(0, b.amount)),
    bills
        .where((b) {
          final due = b.dueOn;
          return due != null && !due.isBefore(start) && due.isBefore(end);
        })
        .fold(0, (s, b) => s + b.outstanding),
  );
});

class BillsState {
  const BillsState({this.filter = BillFilter.all});
  final BillFilter filter;
}

final billsControllerProvider = NotifierProvider.autoDispose
    .family<BillsController, BillsState, String>(BillsController.new);

class BillsController extends Notifier<BillsState> {
  BillsController(this.workspaceId);
  final String workspaceId;

  @override
  BillsState build() => const BillsState();

  BillsList get _list => ref.read(billsListProvider(workspaceId).notifier);

  void filter(BillFilter value) => state = BillsState(filter: value);

  /// Records [kobo] against [bill]. Returns false when it failed.
  Future<bool> payKobo(WorkspaceRecord bill, int kobo) async {
    if (kobo <= 0) return false;
    try {
      await _list.pay(bill, kobo);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Adds a bill. Live bills need a name and an amount and take a due
  /// date; the preview fills blanks with its examples and typed due text.
  Future<BillAddOutcome> add({
    required String name,
    required String amount,
    required String due,
    DateTime? dueDate,
    required String fallbackName,
    required String fallbackDue,
  }) async {
    final live = ref.read(environmentProvider).isLive;
    final naira = int.tryParse(amount.replaceAll(RegExp('[^0-9]'), '')) ?? 0;
    final title = name.trim();
    if (live && (title.isEmpty || naira <= 0)) return BillAddOutcome.invalid;
    final BillDraft draft = live
        ? (name: title, amount: naira * 100, due: dueDate, dueText: '')
        : (
            name: title.isEmpty ? fallbackName : title,
            amount: (naira == 0 ? 15000 : naira) * 100,
            due: dueDate,
            dueText: due.trim().isEmpty ? fallbackDue : due.trim(),
          );
    try {
      await _list.add(draft);
      return BillAddOutcome.added;
    } catch (_) {
      return BillAddOutcome.failed;
    }
  }
}
