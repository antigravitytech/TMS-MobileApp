import 'dart:math' as math;

import 'project_plan.dart';
import 'work_calendar.dart';

typedef Commitment = ({BudgetEntry entry, double consumed});

/// Budget figures. The forecast is what was spent, plus commitments not yet
/// invoiced, plus the estimate for the rest, so nothing counts twice.
class MoneySummary {
  MoneySummary(PlanBudget b)
    : budget = b.cap > 0 ? b.cap : null,
      remaining = b.remaining,
      revenue = (b.revenue ?? 0) == 0 ? null : b.revenue,
      actual = b.entries
          .where((e) => e.kind == EntryKind.actual)
          .fold(0, (sum, e) => sum + e.amount),
      commitments = [
        for (final c in b.entries)
          if (c.kind == EntryKind.commitment)
            (
              entry: c,
              consumed: b.entries
                  .where(
                    (e) => e.kind == EntryKind.actual && e.consumes == c.id,
                  )
                  .fold(0, (sum, e) => sum + e.amount),
            ),
      ];

  /// Null when no budget was set.
  final double? budget;
  final double? revenue;
  final double actual, remaining;
  final List<Commitment> commitments;

  double get outstanding => commitments.fold(
    0,
    (sum, c) => sum + math.max(0, c.entry.amount - c.consumed),
  );
  double get forecast => actual + outstanding + remaining;
  double? get unspent => budget == null ? null : budget! - actual;
  double? get available =>
      budget == null ? null : budget! - actual - outstanding;

  /// The forecast as a share of the budget.
  double? get exposure => budget == null ? null : forecast / budget!;
  double? get margin => revenue == null ? null : revenue! - forecast;
  double? get marginShare => revenue == null ? null : margin! / revenue!;
}

MoneySummary money(ProjectPlan p) => MoneySummary(p.budget);

/// Earned value: how much of the approved budget the accepted work is
/// worth, against what should be done by now and what was spent.
class EarnedValue {
  const EarnedValue({
    required this.bac,
    required this.pv,
    required this.ev,
    required this.ac,
  });
  final double bac, pv, ev, ac;
  double? get spi => pv == 0 ? null : ev / pv;
  double? get cpi => ac == 0 ? null : ev / ac;
  double get cv => ev - ac;
  double get sv => ev - pv;
  double? get eac => ac == 0 || ev == 0 ? null : bac / (ev / ac);
}

/// Null without an approved cost baseline.
EarnedValue? earnedValue(ProjectPlan p, {DateTime? asOf}) {
  final base = p.costBaseline;
  if (base == null || base.curve.isEmpty) return null;
  final now = asOf ?? today();
  var planned = 0.0;
  for (final (at, amount) in base.curve) {
    if (!at.isAfter(now)) planned = amount;
  }
  return EarnedValue(
    bac: base.bac,
    pv: planned,
    ev: p.deliverables
        .where((d) => d.accepted)
        .fold(0, (sum, d) => sum + (d.budget ?? 0)),
    ac: money(p).actual,
  );
}

extension BudgetEdits on PlanBudget {
  /// Adds a cost or a commitment. Anything not already promised comes out
  /// of the estimate for the rest. False when the invoice is already here.
  bool add(BudgetEntry entry) {
    final invoice = entry.externalId;
    if (invoice != null && entries.any((e) => e.externalId == invoice)) {
      return false;
    }
    entries.add(entry);
    if (entry.consumes == null) {
      remaining = math.max(0, remaining - entry.amount);
    }
    return true;
  }

  /// Moves the budget by [cost], never below zero.
  void extend(double cost) {
    final to = math.max(0.0, cap + cost);
    remaining = math.max(0, remaining + (to - cap));
    cap = to;
  }

  /// Sets the budget; what isn't spent yet becomes the estimate.
  void setCap(double to) {
    cap = math.max(0, to);
    remaining = math.max(0, cap - MoneySummary(this).actual);
  }
}
