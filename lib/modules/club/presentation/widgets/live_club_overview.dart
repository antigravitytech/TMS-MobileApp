import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../specials/presentation/widgets/special_live_workers.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../application/club_controller.dart';
import '../../domain/club_attendance_mark.dart';

/// Live Club Home, as in the prototype: the season countdown from the space
/// headline, the next session, fees collected, who's coming, the newest
/// notice and today's summaries from the officials.
class LiveClubOverview extends StatelessWidget {
  const LiveClubOverview({
    super.key,
    required this.view,
    required this.data,
    required this.onTab,
  });

  final ClubView view;
  final LiveHomeData data;
  final ValueChanged<ClubTab> onTab;

  @override
  Widget build(BuildContext c) {
    final locale = c.locale.toString();
    final number = NumberFormat.decimalPattern(locale);
    final headline = dashboardObject(data.object('space')['headline']);
    final date = dashboardDate(headline['date']);
    final days = date == null ? null : daysUntil(date, view.today);
    final members = dashboardCount(headline['members']);
    final next = view.upcoming.firstOrNull;
    final coming = view.attendance
        .where((a) => a.status == ClubAttendanceMark.present.status)
        .length;
    final notice = view.notices.firstOrNull;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        DesignEntrance(
          child: SpecialCountdownHero(
            days: days != null && days >= 0 ? days : null,
            chip: c.tr('club.chip'),
            title: dashboardText(headline['title'], c.tr('club.live.season')),
            line: [
              if (date != null) DateFormat.MMMEd(locale).format(date),
              if (members != null)
                c.plural(
                  'committee.live.members',
                  members,
                  namedArgs: {'n': number.format(members)},
                ),
            ].join(' · '),
            intro: c.tr('club.intro'),
          ),
        ),
        const SizedBox(height: DesignSpace.item),
        DesignEntrance(
          order: 1,
          child: SpecialKpiGrid([
            (
              next == null
                  ? '–'
                  : DateFormat('EEE d', locale).format(next.date!),
              next == null
                  ? c.tr('club.kpi.no_session')
                  : next.fields['time']?.isNotEmpty == true
                  ? '${next.title} · ${DateFormat.Hm(locale).format(next.date!)}'
                  : next.title,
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
              '${number.format(coming)}/${number.format(view.attendance.length)}',
              c.tr('club.kpi.coming'),
              TmsIcons.people,
              DesignColor.amber,
              () => onTab(ClubTab.attendance),
            ),
            (
              number.format(view.notices.length),
              notice?.title ?? c.tr('club.kpi.no_notice'),
              TmsIcons.announcement,
              null,
              () => onTab(ClubTab.notices),
            ),
          ]),
        ),
        const SizedBox(height: DesignSpace.item),
        DesignEntrance(
          order: 2,
          child: SpecialLiveWorkers(data: data, title: 'club.live.workers'),
        ),
      ],
    );
  }
}
