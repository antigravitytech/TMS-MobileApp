import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../application/committee_controller.dart';
import '../../data/committee_reference.dart';

class CommitteeOverview extends StatelessWidget {
  const CommitteeOverview({
    super.key,
    required this.view,
    required this.onTab,
    this.live = false,
  });
  final CommitteeView view;
  final bool live;
  final ValueChanged<CommitteeTab> onTab;
  @override
  Widget build(BuildContext c) {
    final locale = c.locale.toString();
    final term = view.term;
    final next = view.upcoming.firstOrNull;
    final poll = view.decision;
    final votes = poll?.votes ?? const <int>[];
    final highest = votes.fold(0, (a, b) => a > b ? a : b);
    final tied = votes.where((count) => count == highest).length > 1;
    final lead = highest == 0 || (live && tied) ? -1 : votes.indexOf(highest);
    final demo = view.space.records.any(
      (r) => r.id.startsWith(committeeRefPrefix),
    );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        if (term?.date != null)
          DesignEntrance(
            child: SpecialCountdownHero(
              days: daysUntil(term!.date!, view.today),
              chip: c.tr('committee.chip'),
              title: c.tr('committee.term_ends'),
              line: c.tr(
                'committee.term_line',
                namedArgs: {
                  'date': DateFormat.yMMMEd(locale).format(term.date!),
                  'n': '${view.members}',
                },
              ),
              intro: c.tr('committee.intro'),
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
                  ? c.tr('committee.kpi.no_meeting')
                  : live && next.fields['time']?.isNotEmpty != true
                  ? next.title
                  : '${next.title} · ${DateFormat.Hm(locale).format(next.date!)}',
              TmsIcons.calendar,
              DesignColor.blue,
              () => onTab(CommitteeTab.meetings),
            ),
            (
              NumberFormat.decimalPattern(locale).format(view.openActions),
              c.tr('committee.kpi.actions'),
              TmsIcons.checkSquare,
              DesignColor.amber,
              () => onTab(CommitteeTab.actions),
            ),
            (
              NumberFormat.decimalPattern(locale).format(view.minutes.length),
              c.tr(
                live
                    ? 'committee.live.posted_minutes'
                    : 'committee.kpi.minutes',
              ),
              TmsIcons.file,
              null,
              () => onTab(CommitteeTab.minutes),
            ),
            (
              lead < 0 ? '–' : poll!.options[lead],
              poll == null
                  ? c.tr('committee.kpi.no_decision')
                  : live
                  ? c.tr(
                      lead < 0
                          ? 'committee.tabs.decisions'
                          : 'committee.live.leading',
                    )
                  : c.tr('committee.kpi.leading'),
              TmsIcons.barChart,
              DesignColor.teal,
              () => onTab(CommitteeTab.decisions),
            ),
          ]),
        ),
        if (demo) ...[
          const SizedBox(height: 12),
          DesignEntrance(
            order: 2,
            child: SpecialWorkersCard(
              title: c.tr('committee.workers_title'),
              blockers: c.tr('committee.workers_blockers'),
            ),
          ),
        ],
      ],
    );
  }
}
