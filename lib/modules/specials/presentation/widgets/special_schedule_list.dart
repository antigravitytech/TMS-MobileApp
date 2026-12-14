import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/dated_row.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_icon_action.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import 'special_compose.dart';
import 'special_records.dart';

/// A Space schedule module (committee meetings, club sessions), as on the
/// web: upcoming items soonest first with a "Soon" pill for today and
/// tomorrow, then past ones dimmed, newest first. Each card shows the date
/// block, when and where, who leads it and the agenda or note; the add
/// button sits below the list.
class SpecialScheduleList extends StatelessWidget {
  const SpecialScheduleList({
    super.key,
    required this.section,
    required this.meetings,
    required this.today,
    required this.introKey,
    required this.addKey,
    required this.leadKey,
    required this.onAdd,
    required this.onRemove,
  });

  final WorkspaceSection section;

  /// Every item, soonest first.
  final List<WorkspaceRecord> meetings;
  final DateTime today;

  /// Copy keys: the tab intro, the add button and the lead line, which
  /// takes `name` ("Chair: {name}").
  final String introKey, addKey, leadKey;

  /// Null while a save runs.
  final VoidCallback? onAdd;
  final ValueChanged<WorkspaceRecord>? onRemove;

  @override
  Widget build(BuildContext c) {
    final upcoming = [
      for (final m in meetings)
        if (!DateUtils.dateOnly(m.date!).isBefore(today)) m,
    ];
    final past = [
      for (final m in meetings.reversed)
        if (DateUtils.dateOnly(m.date!).isBefore(today)) m,
    ];
    final number = NumberFormat.decimalPattern(c.locale.toString());
    var order = 0;
    Widget card(WorkspaceRecord m, {bool past = false}) => Padding(
      key: ValueKey(m.id),
      padding: const EdgeInsets.only(bottom: 10),
      child: DesignEntrance(
        order: order++,
        child: Opacity(
          opacity: past ? .6 : 1,
          child: _MeetingCard(
            meeting: m,
            leadKey: leadKey,
            soon:
                !past &&
                DateUtils.dateOnly(m.date!).difference(today).inDays <= 1,
            onRemove: onRemove,
          ),
        ),
      ),
    );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        specialIntro(c, introKey),
        if (meetings.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SpecialEmpty(section.name),
          )
        else ...[
          _Heading(
            c.tr(
              'specials.schedule.upcoming',
              namedArgs: {'n': number.format(upcoming.length)},
            ),
          ),
          if (upcoming.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                c.tr('specials.schedule.none_upcoming'),
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ),
          for (final m in upcoming) card(m),
          if (past.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Heading(c.tr('specials.schedule.past')),
            for (final m in past) card(m, past: true),
          ],
        ],
        const SizedBox(height: 2),
        DesignButton(
          c.tr(addKey),
          icon: TmsIcons.add,
          secondary: true,
          onPressed: onAdd,
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: DesignSpace.label),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: .9,
          fontWeight: FontWeight.w700,
          color: c.muted,
        ),
      ),
    ),
  );
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({
    required this.meeting,
    required this.leadKey,
    required this.soon,
    required this.onRemove,
  });

  final WorkspaceRecord meeting;
  final String leadKey;
  final bool soon;
  final ValueChanged<WorkspaceRecord>? onRemove;

  @override
  Widget build(BuildContext c) {
    final locale = c.locale.toString();
    final m = meeting;
    // The agenda reads as tags when it's a list of short points.
    final points = [
      for (final line in m.notes.split('\n'))
        if (line.trim().isNotEmpty)
          line.trim().replaceFirst(RegExp(r'^[-•*]\s*'), ''),
    ];
    final tags = points.length > 1 && points.every((p) => p.length <= 40);
    return KitCard(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DatedRow(
            date: m.date!,
            title: m.title,
            meta: [
              DateFormat.MMMEd(locale).format(m.date!),
              if (m.fields['time']?.isNotEmpty == true)
                DateFormat.Hm(locale).format(m.date!),
              m.group,
              if (m.person.isNotEmpty)
                c.tr(leadKey, namedArgs: {'name': m.person}),
            ].where((s) => s.isNotEmpty).join(' · '),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (soon)
                  KitStatus(c.tr('specials.schedule.soon'), DesignColor.amber),
                if (onRemove case final remove?)
                  TmsIconAction(
                    icon: TmsIcons.delete,
                    tooltip: c.tr('workspaces.remove'),
                    onTap: () => remove(m),
                  ),
              ],
            ),
          ),
          if (points.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(74, 0, 16, 12),
              child: tags
                  ? Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final p in points) KitTag(p)],
                    )
                  : Text(
                      m.notes.trim(),
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
            ),
        ],
      ),
    );
  }
}
