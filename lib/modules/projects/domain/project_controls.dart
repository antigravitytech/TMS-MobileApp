import 'plan_json.dart';
import 'work_calendar.dart';

part 'project_governance.dart';

/// Money spent (an approved actual) or promised (a commitment).
enum EntryKind { actual, commitment }

class BudgetEntry {
  BudgetEntry({
    required this.id,
    required this.kind,
    required this.amount,
    required this.label,
    required this.at,
    this.supplier = '',
    this.consumes,
    this.externalId,
    this.by,
    Json? rest,
  }) : rest = rest ?? {};

  factory BudgetEntry.fromJson(Json e, DateTime start) => BudgetEntry(
    id: jsonText(e['id']),
    kind: e['kind'] == 'commitment' ? EntryKind.commitment : EntryKind.actual,
    amount: jsonNumber(e['amount'])?.toDouble() ?? 0,
    label: jsonText(e['label']),
    supplier: jsonText(e['supplier']),
    consumes: jsonMaybe(e['consumes']),
    externalId: jsonMaybe(e['external_id']),
    by: jsonMaybe(e['by']),
    at: parseDay(e['at']) ?? start,
    rest: e,
  );

  final String id, label, supplier;
  final EntryKind kind;

  /// Naira.
  final double amount;
  final DateTime at;

  /// The commitment an actual invoices against.
  final String? consumes;

  /// The invoice number, so one invoice never counts twice.
  final String? externalId;
  final String? by;
  final Json rest;

  Json toJson() =>
      {
          ...rest,
          'id': id,
          'kind': kind.name,
          'amount': amount,
          'label': label,
          if (!rest.containsKey('at')) 'at': isoDay(at),
        }
        ..put('supplier', supplier.isEmpty ? null : supplier)
        ..put('consumes', consumes)
        ..put('external_id', externalId)
        ..put('by', by);
}

/// The budget: [cap] is what may be spent, [remaining] the estimate for
/// work not yet spent or promised.
class PlanBudget {
  PlanBudget({
    this.cap = 0,
    double? remaining,
    this.revenue,
    this.revenueBasis,
    List<BudgetEntry>? entries,
    Json? rest,
  }) : remaining = remaining ?? cap,
       entries = entries ?? [],
       rest = rest ?? {};

  factory PlanBudget.fromJson(Json b, DateTime start) => PlanBudget(
    cap: jsonNumber(b['cap'])?.toDouble() ?? 0,
    remaining: jsonNumber(b['remaining'])?.toDouble(),
    revenue: jsonNumber(b['revenue'])?.toDouble(),
    revenueBasis: jsonMaybe(b['revenue_basis']),
    entries: [
      for (final e in jsonRows(b['entries'])) BudgetEntry.fromJson(e, start),
    ],
    rest: b,
  );

  double cap, remaining;
  final double? revenue;
  final String? revenueBasis;
  final List<BudgetEntry> entries;
  final Json rest;

  Json toJson() =>
      {
          ...rest,
          'cap': cap,
          'remaining': remaining,
          'entries': [for (final e in entries) e.toJson()],
        }
        ..put('revenue', revenue)
        ..put('revenue_basis', revenueBasis);
}

class CostBaseline {
  CostBaseline({
    required this.bac,
    required this.approved,
    required this.curve,
    Json? rest,
  }) : rest = rest ?? {};

  static CostBaseline? fromJson(Object? v, DateTime start) {
    final c = jsonObject(v);
    if (c.isEmpty) return null;
    return CostBaseline(
      bac: jsonNumber(c['bac'])?.toDouble() ?? 0,
      approved: parseDay(c['approved']) ?? start,
      curve: [
        if (c['curve'] case final List<dynamic> points)
          for (final p in points)
            if (p is List && p.length > 1)
              if (parseDay(p[0]) case final at?)
                (at, jsonNumber(p[1])?.toDouble() ?? 0),
      ],
      rest: c,
    );
  }

  /// The whole approved budget, and how much of it should be earned by
  /// each date.
  final double bac;
  final DateTime approved;
  final List<(DateTime, double)> curve;
  final Json rest;
  Json toJson() => rest.isNotEmpty
      ? rest
      : {
          'bac': bac,
          'approved': isoDay(approved),
          'curve': [
            for (final (at, amount) in curve) [isoDay(at), amount],
          ],
        };
}

/// A frozen plan: each task's planned start and finish, and milestone dates.
class Baseline {
  Baseline({
    required this.version,
    required this.at,
    this.approved = true,
    this.by = '',
    this.note = '',
    Map<String, (DateTime, DateTime)>? tasks,
    Map<String, DateTime?>? milestones,
    Json? rest,
  }) : tasks = tasks ?? {},
       milestones = milestones ?? {},
       rest = rest ?? {};

  factory Baseline.fromJson(Json b, DateTime start) => Baseline(
    version: jsonNumber(b['v'])?.toInt() ?? 1,
    at: parseDay(b['at']) ?? start,
    approved: b['approved'] == true,
    by: jsonText(b['by']),
    note: jsonText(b['note']),
    tasks: {
      for (final MapEntry(:key, :value) in jsonObject(b['tasks']).entries)
        if (value is Map)
          if ((parseDay(value['es']), parseDay(value['ef'])) case (
            final es?,
            final ef?,
          ))
            key: (es, ef),
    },
    milestones: {
      for (final MapEntry(:key, :value) in jsonObject(b['milestones']).entries)
        key: parseDay(value),
    },
    rest: b,
  );

  final int version;
  final DateTime at;
  final bool approved;
  final String by, note;
  final Map<String, (DateTime, DateTime)> tasks;
  final Map<String, DateTime?> milestones;
  final Json rest;

  /// A baseline is never edited, so one the server sent goes back as it is.
  Json toJson() => rest.isNotEmpty
      ? rest
      : {
          'v': version,
          'at': isoDay(at),
          'approved': approved,
          'by': by,
          'note': note,
          'tasks': {
            for (final MapEntry(:key, :value) in tasks.entries)
              key: {'es': isoDay(value.$1), 'ef': isoDay(value.$2)},
          },
          'milestones': {
            for (final MapEntry(:key, :value) in milestones.entries)
              key: isoOrNull(value),
          },
        };
}

/// A weekly report frozen when saved, with the facts of that day.
class PlanSnapshot {
  PlanSnapshot(this.rest);
  final Json rest;
  String get id => jsonText(rest['id']);
  String get at => jsonText(rest['at']);
  String get narrative => jsonText(rest['narrative']);
  Json get _facts => jsonObject(rest['facts']);
  double? get delivery => jsonNumber(_facts['delivery'])?.toDouble();
  double? get completion => jsonNumber(_facts['completion'])?.toDouble();
  List<(String, DateTime?)> get milestones => [
    for (final m in jsonRows(_facts['milestones']))
      (jsonText(m['name']), parseDay(m['date'])),
  ];
  Json toJson() => rest;
}

/// A file kept with the plan, which grows a version when replaced.
class PlanFile {
  PlanFile(this.rest);
  final Json rest;
  String get id => jsonText(rest['id']);
  String get name => jsonText(rest['name']);
  String? get url => jsonMaybe(rest['url']);
  int get version => jsonNumber(rest['version'])?.toInt() ?? 1;
  String get by => jsonText(rest['by']);
  String? get deliverable => jsonMaybe(rest['deliverable']);
  DateTime? get day => parseDay(rest['at']);
  Json toJson() => rest;
}

/// Something an automation did, and the event it did it for.
class AutomationRun {
  AutomationRun({
    required this.at,
    required this.rule,
    required this.key,
    this.skipped = false,
    this.result = '',
  });
  factory AutomationRun.fromJson(Json r) => AutomationRun(
    at: jsonText(r['at']),
    rule: jsonText(r['rule']),
    key: jsonText(r['key']),
    skipped: r['skipped'] == true,
    result: jsonText(r['result']),
  );
  final String at, rule, key, result;
  final bool skipped;
  Json toJson() => {
    'at': at,
    'rule': rule,
    'key': key,
    'skipped': skipped,
    'result': result,
  };
}

/// A specialist asked for from outside the team, for a number of hours.
class CapacityBooking {
  CapacityBooking({
    required this.id,
    required this.skill,
    required this.hours,
    this.pending = true,
    Json? rest,
  }) : rest = rest ?? {};
  factory CapacityBooking.fromJson(Json b) => CapacityBooking(
    id: jsonText(b['id']),
    skill: jsonText(b['skill']),
    hours: jsonNumber(b['hours'])?.toInt() ?? 0,
    pending: jsonText(b['status'], 'pending') == 'pending',
    rest: b,
  );
  final String id, skill;
  final int hours;
  bool pending;
  final Json rest;
  Json toJson() => {
    ...rest,
    'id': id,
    'skill': skill,
    'hours': hours,
    'status': pending ? 'pending' : 'approved',
  };
}
