import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/club_controller.dart';
import '../../data/club_reference.dart';
import '../../domain/club_attendance_mark.dart';

class ClubOverview extends StatelessWidget {
  const ClubOverview({
    super.key,
    required this.view,
    required this.onTab,
    this.live = false,
  });
  final ClubView view;
  final bool live;
  final ValueChanged<ClubTab> onTab;
  @override
  Widget build(BuildContext c) {
    final locale = c.locale.toString();
    final season = view.season;
    final next = view.upcoming.firstOrNull;
    final demo = view.space.records.any((r) => r.id.startsWith(clubRefPrefix));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        if (season?.date != null)
          DesignEntrance(
            child: SpecialCountdownHero(
              days: daysUntil(season!.date!, view.today),
              chip: c.tr('club.chip'),
              title: season.title,
              line: c.tr(
                'club.season_line',
                namedArgs: {
                  'date': DateFormat.MMMEd(locale).format(season.date!),
                  'n': '${view.members}',
                },
              ),
              intro: c.tr('club.intro'),
            ),
          ),
        const SizedBox(height: 12),
        DesignEntrance(
          order: 1,
          child: SpecialKpiGrid([
            (
              next == null
                  ? '–'
                  : DateFormat('EEE d', locale).format(next.date!),
              next == null
                  ? c.tr('club.kpi.no_session')
                  : live && next.fields['time']?.isNotEmpty != true
                  ? next.title
                  : '${next.title} · ${DateFormat.Hm(locale).format(next.date!)}',
              TmsIcons.calendar,
              DesignColor.blue,
              () => onTab(ClubTab.sessions),
            ),
            (
              specialMoney(c, view.collected),
              c.plural(
                'club.kpi.fees',
                view.owing,
                namedArgs: {'target': specialMoney(c, view.target)},
              ),
              TmsIcons.card,
              DesignColor.green,
              () => onTab(ClubTab.fees),
            ),
            (
              '${view.marked(0, live: live)}/${view.attendance.length}',
              c.tr(live ? 'club.live.attendance_present' : 'club.kpi.coming'),
              TmsIcons.people,
              DesignColor.amber,
              () => onTab(ClubTab.attendance),
            ),
            (
              '${view.notices.length}',
              view.notices.isEmpty
                  ? c.tr('club.kpi.no_notice')
                  : live
                  ? c.tr('club.tabs.notices')
                  : c.plural('club.kpi.notices', view.notices.length),
              TmsIcons.announcement,
              null,
              () => onTab(ClubTab.notices),
            ),
          ]),
        ),
        if (demo) ...[
          const SizedBox(height: 12),
          DesignEntrance(
            order: 2,
            child: SpecialWorkersCard(
              title: c.tr('club.workers_title'),
              blockers: c.tr('club.workers_blockers'),
            ),
          ),
        ],
      ],
    );
  }
}

/// Attendance tab: counts per mark, then each member with a
/// Present / Maybe / Absent switch.
class ClubAttendance extends StatelessWidget {
  const ClubAttendance({
    super.key,
    required this.view,
    required this.onMark,
    required this.onAdd,
    this.live = false,
    this.busy = false,
  });
  final ClubView view;
  final void Function(WorkspaceRecord, ClubAttendanceMark) onMark;
  final VoidCallback onAdd;
  final bool live, busy;
  static const _tones = [KitColor.done, KitColor.submitted, KitColor.overdue];

  @override
  Widget build(BuildContext c) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
    children: [
      specialIntro(
        c,
        live ? 'club.live.attendance_intro' : 'club.attendance_intro',
      ),
      DesignEntrance(
        child: Row(
          spacing: 8,
          children: [
            for (final mark in ClubAttendanceMark.values)
              Expanded(
                child: KitCard(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${view.marked(mark.index, live: live)}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _tones[mark.index],
                        ),
                      ),
                      Text(
                        c.tr('club.marks.${mark.name}'),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (view.attendance.isEmpty)
        SpecialEmpty(
          'attendance',
          detailKey: live ? 'club.live.attendance_empty' : null,
        )
      else
        DesignEntrance(
          order: 1,
          child: KitList(
            children: [
              for (final a in view.attendance)
                Padding(
                  key: ValueKey(a.id),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        spacing: 12,
                        children: [
                          DesignAvatar(
                            kitPerson(a.title).$1,
                            size: 40,
                            color: kitPerson(a.title).$2,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  [
                                    a.person,
                                    a.group,
                                  ].where((s) => s.isNotEmpty).join(' · '),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      KitSegment<ClubAttendanceMark>(
                        values: ClubAttendanceMark.values,
                        selected: live
                            ? ClubAttendanceMark.fromStatus(a.status)
                            : ClubAttendanceMark.values
                                  .where((mark) => mark.index == a.mark)
                                  .firstOrNull,
                        label: (mark) => c.tr('club.marks.${mark.name}'),
                        onChanged: busy ? null : (mark) => onMark(a, mark),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      DesignButton(
        c.tr('club.add_member'),
        secondary: true,
        onPressed: busy ? null : onAdd,
      ),
    ],
  );
}
