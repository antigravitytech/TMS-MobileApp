import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart' hide Baseline;

import '../../../../shared/design/design_tokens.dart';
import '../../domain/project_automations.dart';
import '../../domain/project_health.dart';
import '../../domain/project_plan.dart';

/// How the project screens word and colour what the plan holds.

String projectDay(BuildContext context, DateTime? day) => day == null
    ? '—'
    : DateFormat('d MMM y', context.locale.toString()).format(day);

/// A day without its year, for tight lines.
String projectShortDay(BuildContext context, DateTime? day) => day == null
    ? '—'
    : DateFormat('d MMM', context.locale.toString()).format(day);

String naira(BuildContext context, double? amount) => amount == null
    ? '—'
    : NumberFormat.currency(
        locale: context.locale.toString(),
        symbol: '₦',
        decimalDigits: 0,
      ).format(amount.round());

/// A share as a whole percent; "N/A" when there is nothing to share.
String percentText(BuildContext context, double? share) => share == null
    ? context.tr('project.health.na')
    : '${(share * 100).round()}%';

String modeName(BuildContext context, String mode) =>
    context.tr('project.mode.$mode');

String roleName(BuildContext context, String role) =>
    context.tr('project.role.$role.name');

/// The project's word for the overall health.
String healthName(BuildContext context, OverallHealth h) =>
    context.tr(switch (h) {
      OverallHealth.notAssessed => 'project.health.not_assessed',
      OverallHealth.needsUpdate => 'project.health.needs_update',
      _ => 'project.health.${h.name}',
    });

String levelName(BuildContext context, HealthLevel level) =>
    context.tr('project.health.${level.name}');

String taskStateName(BuildContext context, PlanTaskState s) =>
    context.tr('project.work.${s.name}');

String deliverableStateName(BuildContext context, DeliverableState s) =>
    context.tr('project.del.${s.code}');

Map<String, String> _facts(
  BuildContext context,
  Map<String, Object> facts,
  String Function(String id)? nameOf,
) => {
  for (final MapEntry(:key, :value) in facts.entries)
    key: switch (value) {
      final DateTime day => projectDay(context, day),
      final num money when key == 'budget' || key == 'forecast' => naira(
        context,
        money.toDouble(),
      ),
      final DeliverableState s => context.tr('project.state.${s.code}'),
      final GateStatus s => context.tr('project.state.${s.code}'),
      final String id when key == 'who' && nameOf != null => nameOf(id),
      _ => '$value',
    },
};

/// Why the health is what it is, in words.
String reasonText(BuildContext context, HealthReason r) {
  final key = 'project.reason.${r.key}';
  final facts = _facts(context, r.facts, null);
  return switch (r.facts['count']) {
    final int n when r.key != 'closedOpen' => context.plural(
      key,
      n,
      namedArgs: facts,
    ),
    _ => context.tr(key, namedArgs: facts),
  };
}

/// What an automation sees or did, in words.
String automationText(
  BuildContext context,
  AutomationEvent e,
  String Function(String id) nameOf,
) {
  final key = 'project.auto_event.${e.rule}';
  final facts = {'date': '—', ..._facts(context, e.facts, nameOf)};
  return switch ((e.rule, e.facts['count'])) {
    ('AUTO-02' || 'AUTO-07' || 'AUTO-14', final int n) => context.plural(
      key,
      n,
      namedArgs: facts,
    ),
    _ => context.tr(key, namedArgs: facts),
  };
}

// ── Colours ───────────────────────────────────────────────────────────

Color levelColor(BuildContext context, HealthLevel level) => switch (level) {
  HealthLevel.green => DesignColor.green,
  HealthLevel.amber => DesignColor.amber,
  HealthLevel.red => DesignColor.red,
  HealthLevel.na => context.muted,
};

Color healthColor(BuildContext context, OverallHealth h) => switch (h) {
  OverallHealth.green || OverallHealth.complete => DesignColor.green,
  OverallHealth.amber || OverallHealth.needsUpdate => DesignColor.amber,
  OverallHealth.red => DesignColor.red,
  OverallHealth.closed => DesignColor.teal,
  OverallHealth.notAssessed => context.muted,
};

Color taskStateColor(BuildContext context, PlanTaskState s) => switch (s) {
  PlanTaskState.doing => DesignColor.blue,
  PlanTaskState.blocked => DesignColor.red,
  PlanTaskState.done => DesignColor.green,
  _ => context.muted,
};

Color deliverableColor(BuildContext context, DeliverableState s) => switch (s) {
  DeliverableState.inProgress => DesignColor.blue,
  DeliverableState.submitted || DeliverableState.changed => DesignColor.amber,
  DeliverableState.accepted => DesignColor.green,
  DeliverableState.returned => DesignColor.red,
  _ => context.muted,
};

/// A `#rrggbb` colour, or the app's purple.
Color projectColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return value == null || hex.length != 7
      ? DesignColor.purple
      : Color(0xff000000 | value);
}
