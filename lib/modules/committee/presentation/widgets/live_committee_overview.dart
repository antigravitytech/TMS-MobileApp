import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../specials/presentation/widgets/special_live_workers.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../application/committee_controller.dart';

/// Live Committee Home, as in the prototype: the term's countdown from the
/// space headline, the next meeting, open action items, posted minutes,
/// the newest decision poll and today's member summaries.
class LiveCommitteeOverview extends StatelessWidget {
  const LiveCommitteeOverview({
    super.key,
    required this.view,
    required this.data,
    required this.onTab,
  });

  final CommitteeView view;
  final LiveHomeData data;
  final ValueChanged<CommitteeTab> onTab;

  @override
  Widget build(BuildContext c) {
    final locale = c.locale.toString();
    final number = NumberFormat.decimalPattern(locale);
    final headline = dashboardObject(data.object('space')['headline']);
    final date = dashboardDate(headline['date']);
    final days = date == null ? null : daysUntil(date, view.today);
    final members = dashboardCount(headline['members']);
    final next = view.upcoming.firstOrNull;
    final poll = view.decision;
    final votes = poll?.votes ?? const <int>[];
    final highest = votes.fold(0, (a, b) => a > b ? a : b);
    final tied = votes.where((count) => count == highest).length > 1;
    final lead = highest == 0 || tied ? -1 : votes.indexOf(highest);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        DesignEntrance(
          child: SpecialCountdownHero(
            days: days != null && days >= 0 ? days : null,
            chip: c.tr('committee.chip'),
            title: dashboardText(
              headline['title'],
              c.tr('committee.term_ends'),
            ),
            line: [
              if (date != null) DateFormat.yMMMEd(locale).format(date),
              if (members != null)
                c.plural(
                  'committee.live.members',
                  members,
                  namedArgs: {'n': number.format(members)},
                ),
            ].join(' · '),
            intro: c.tr('committee.intro'),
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
                  ? c.tr('committee.kpi.no_meeting')
                  : next.fields['time']?.isNotEmpty == true
                  ? '${next.title} · ${DateFormat.Hm(locale).format(next.date!)}'
                  : next.title,
              TmsIcons.calendar,
              DesignColor.blue,
              () => onTab(CommitteeTab.meetings),
            ),
            (
              number.format(view.openActions),
              c.tr('committee.kpi.actions'),
              TmsIcons.checkSquare,
              DesignColor.amber,
              () => onTab(CommitteeTab.actions),
            ),
            (
              number.format(view.minutes.length),
              c.tr('committee.live.posted_minutes'),
              TmsIcons.file,
              null,
              () => onTab(CommitteeTab.minutes),
            ),
            (
              poll == null
                  ? '–'
                  : lead < 0
                  ? c.tr('committee.live.no_lead')
                  : poll.options[lead],
              poll?.title ?? c.tr('committee.kpi.no_decision'),
              TmsIcons.barChart,
              DesignColor.teal,
              () => onTab(CommitteeTab.decisions),
            ),
          ]),
        ),
        const SizedBox(height: DesignSpace.item),
        DesignEntrance(
          order: 2,
          child: SpecialLiveWorkers(
            data: data,
            title: 'committee.live.workers',
          ),
        ),
      ],
    );
  }
}
