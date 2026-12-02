part of 'live_project_detail_repository.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
List<_Json> _list(Object? v) => (v as List? ?? const []).cast<_Json>();

ProjectControls _readControls(_Json plan) {
  final budget = plan['budget'] as _Json? ?? const {};
  final cost = plan['cost_baseline'] as _Json?;
  return ProjectControls(
    budget: _num(budget['cap']),
    revenue: (budget['revenue'] as num?)?.toDouble(),
    entries: [
      for (final e in _list(budget['entries']))
        BudgetEntry(
          id: e['id'] as String,
          kind: e['kind'] == 'commitment'
              ? EntryKind.commitment
              : EntryKind.actual,
          amount: _num(e['amount']),
          label: e['label'] as String? ?? '',
          supplier: e['supplier'] as String? ?? '',
          consumes: e['consumes'] as String?,
          at: _date(e['at']) ?? DateTime(2000),
        ),
    ],
    costBaseline: cost == null
        ? null
        : (
            bac: _num(cost['bac']),
            approved: _date(cost['approved']) ?? DateTime(2000),
            curve: [
              for (final point in cost['curve'] as List? ?? const [])
                (_date((point as List)[0]) ?? DateTime(2000), _num(point[1])),
            ],
          ),
    baselines: [
      for (final b in _list(plan['baselines']))
        Baseline(
          version: (b['v'] as num).toInt(),
          at: _date(b['at']) ?? DateTime(2000),
          approved: b['approved'] != false,
          by: b['by'] as String? ?? '',
          note: b['note'] as String? ?? '',
          tasks: {
            for (final MapEntry(:key, :value)
                in (b['tasks'] as Map? ?? const {}).entries)
              '$key': (
                _date((value as Map)['es']) ?? DateTime(2000),
                _date(value['ef']) ?? DateTime(2000),
              ),
          },
          milestones: {
            for (final MapEntry(:key, :value)
                in (b['milestones'] as Map? ?? const {}).entries)
              '$key': _date(value),
          },
        ),
    ],
    risks: [
      for (final r in _list(plan['risks']))
        ProjectRisk(
          id: r['id'] as String,
          title: r['title'] as String? ?? '',
          owner: r['owner'] as String? ?? '',
          opened: _date(r['opened']) ?? DateTime(2000),
          issue: r['type'] == 'Issue',
          impact: r['impact'] as String? ?? 'medium',
          likelihood: r['likelihood'] as String? ?? 'medium',
          next: r['next'] as String? ?? '',
          open: r['status'] != 'closed',
        ),
    ],
    changes: [
      for (final c in _list(plan['changes']))
        ScopeChange(
          id: c['id'] as String,
          title: c['title'] as String? ?? '',
          by: c['by'] as String? ?? '',
          at: _date(c['at']) ?? DateTime(2000),
          status: ChangeStatus.values.byName(
            c['status'] as String? ?? 'pending',
          ),
          days: ((c['impact'] as _Json?)?['days'] as num?)?.toInt() ?? 0,
          cost: _num((c['impact'] as _Json?)?['cost']),
        ),
    ],
    gates: [
      for (final g in _list(plan['gates']))
        StageGate(
          id: g['id'] as String,
          name: g['name'] as String? ?? '',
          mandatory: g['mandatory'] == true,
          status: switch (g['status']) {
            'requested' => GateStatus.requested,
            'approved' => GateStatus.approved,
            'conditional' => GateStatus.conditional,
            'rejected' => GateStatus.rejected,
            _ => GateStatus.notStarted,
          },
          evidence: [
            for (final e in _list(g['evidence']))
              (e['name'] as String? ?? '', e['done'] == true),
          ],
          decidedBy: g['decided_by'] as String? ?? '',
          at: _date(g['at']),
          reason: g['reason'] as String? ?? '',
        ),
    ],
    decisions: [
      for (final d in _list(plan['decisions']))
        ProjectDecision(
          id: d['id'] as String,
          title: d['title'] as String? ?? '',
          decided: d['status'] == 'decided',
          decision: d['decision'] as String? ?? '',
          by: d['by'] as String? ?? '',
          at: _date(d['at']),
          requested: _date(d['requested']),
          requiredBy: _date(d['required_by']),
          affects: [for (final a in d['affects'] as List? ?? const []) '$a'],
        ),
    ],
    benefits: [
      for (final b in _list(plan['benefits']))
        Benefit(
          id: b['id'] as String,
          name: b['name'] as String? ?? '',
          baseline: b['baseline'] as String? ?? '',
          target: b['target'] as String? ?? '',
          owner: b['owner'] as String? ?? '',
          due: _date(b['due']),
          status: b['status'] as String? ?? '',
        ),
    ],
    snapshots: [
      for (final s in _list(plan['snapshots']))
        (
          id: s['id'] as String,
          at: _date(s['at']) ?? DateTime(2000),
          narrative: s['narrative'] as String? ?? '',
        ),
    ],
  );
}

/// [rows] with each item's [fields] written over the server's row of the
/// same id, so fields this app doesn't know about are kept.
List<_Json> _overlay<T>(
  Object? rows,
  List<T> items,
  String Function(T) id,
  _Json Function(T) fields,
) {
  final raw = _list(rows);
  return [
    for (final item in items)
      {
        ...raw.firstWhere((r) => r['id'] == id(item), orElse: () => {}),
        ...fields(item),
      },
  ];
}

/// Writes back only the control lists [p] changed since [before], so rows
/// this app only partly read are sent back exactly as the server gave them.
void _writeControls(_Json plan, ProjectDetail before, ProjectDetail p) {
  String day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  String? maybe(DateTime? d) => d == null ? null : day(d);
  final c = p.controls;
  final was = before.controls;
  bool changed(Object a, Object b) => !identical(a, b);
  final budget = plan['budget'] as _Json? ?? {'cap': c.budget, 'entries': []};
  if (changed(was.entries, c.entries)) {
    plan['budget'] = {
      ...budget,
      'entries': _overlay(
        budget['entries'],
        c.entries,
        (e) => e.id,
        (e) => {
          'id': e.id,
          'kind': e.kind.name,
          'amount': e.amount,
          'label': e.label,
          'supplier': e.supplier.isEmpty ? null : e.supplier,
          'consumes': e.consumes,
          'at': day(e.at),
        },
      ),
    };
  }
  if (changed(was.baselines, c.baselines)) {
    plan['baselines'] = [
      for (final b in c.baselines)
        {
          ..._list(
            plan['baselines'],
          ).firstWhere((r) => r['v'] == b.version, orElse: () => {}),
          'v': b.version,
          'at': day(b.at),
          'approved': b.approved,
          'by': b.by,
          'note': b.note,
          'tasks': {
            for (final MapEntry(:key, :value) in b.tasks.entries)
              key: {'es': day(value.$1), 'ef': day(value.$2)},
          },
          'milestones': {
            for (final MapEntry(:key, :value) in b.milestones.entries)
              key: maybe(value),
          },
        },
    ];
  }
  if (changed(was.risks, c.risks)) {
    plan['risks'] = _overlay(
      plan['risks'],
      c.risks,
      (r) => r.id,
      (r) => {
        'id': r.id,
        'type': r.issue ? 'Issue' : 'Risk',
        'title': r.title,
        'owner': r.owner,
        'impact': r.impact,
        'likelihood': r.likelihood,
        'next': r.next,
        'opened': day(r.opened),
        'status': r.open ? 'open' : 'closed',
      },
    );
  }
  if (changed(was.changes, c.changes)) {
    plan['changes'] = _overlay(
      plan['changes'],
      c.changes,
      (ch) => ch.id,
      (ch) => {
        'id': ch.id,
        'title': ch.title,
        'by': ch.by,
        'at': day(ch.at),
        'status': ch.status.name,
        'impact': {
          'days': ch.days,
          'cost': ch.cost,
          'deliverables': <String>[],
          'milestones': <String>[],
        },
        'approvers': <String>[],
      },
    );
  }
  if (changed(was.gates, c.gates)) {
    plan['gates'] = _overlay(
      plan['gates'],
      c.gates,
      (g) => g.id,
      (g) => {
        'id': g.id,
        'name': g.name,
        'mandatory': g.mandatory,
        'status': switch (g.status) {
          GateStatus.notStarted => 'not_started',
          final s => s.name,
        },
        'evidence': [
          for (final (name, done) in g.evidence) {'name': name, 'done': done},
        ],
        'decided_by': g.decidedBy.isEmpty ? null : g.decidedBy,
        'at': maybe(g.at),
        'reason': g.reason.isEmpty ? null : g.reason,
      },
    );
  }
  if (changed(was.decisions, c.decisions)) {
    plan['decisions'] = _overlay(
      plan['decisions'],
      c.decisions,
      (d) => d.id,
      (d) => {
        'id': d.id,
        'title': d.title,
        'status': d.decided ? 'decided' : 'pending',
        'decision': d.decided ? d.decision : null,
        'by': d.by.isEmpty ? null : d.by,
        'at': maybe(d.at),
        'requested': maybe(d.requested),
        'required_by': maybe(d.requiredBy),
        'affects': d.affects,
      },
    );
  }
  if (changed(was.snapshots, c.snapshots)) {
    plan['snapshots'] = _overlay(
      plan['snapshots'],
      c.snapshots,
      (s) => s.id,
      (s) => {
        'id': s.id,
        'at': s.at.toUtc().toIso8601String(),
        'narrative': s.narrative,
        'facts': {
          'milestones': [
            for (final m in p.milestones)
              {
                'name': m.name,
                'date': maybe(milestoneForecast(p, m) ?? m.date),
              },
          ],
          'delivery': deliverableCount(p) == 0
              ? null
              : acceptedCount(p) / deliverableCount(p),
          'completion': tasksDonePercent(p) / 100,
        },
      },
    );
  }
}
