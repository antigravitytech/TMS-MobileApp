import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../specials/presentation/widgets/special_live_workers.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../application/estate_controller.dart';
import '../../application/estate_gate.dart';

/// Live Estate Home, as in the prototype: the space headline with its
/// countdown, levies, gate passes from the Visitor API, open facility
/// issues, the newest poll and today's exco summaries.
class LiveEstateOverview extends ConsumerWidget {
  const LiveEstateOverview({
    super.key,
    required this.view,
    required this.data,
    required this.onTab,
  });

  final EstateView view;
  final LiveHomeData data;
  final ValueChanged<EstateTab> onTab;

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final locale = c.locale.toString();
    final headline = dashboardObject(data.object('space')['headline']);
    final date = dashboardDate(headline['date']);
    final days = date == null ? null : daysUntil(date, view.today);
    final members = dashboardCount(headline['members']);
    final passes = ref
        .watch(estateGateProvider(view.space.id))
        .value
        ?.passes
        .where(
          (pass) =>
              pass.open &&
              !DateUtils.dateOnly(pass.validOn).isBefore(view.today),
        )
        .length;
    final poll = view.poll;
    final votes = poll?.votes ?? const <int>[];
    final lead = votes.isEmpty || votes.every((v) => v == 0)
        ? -1
        : votes.indexOf(votes.reduce((a, b) => a > b ? a : b));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        DesignEntrance(
          child: SpecialCountdownHero(
            days: days != null && days >= 0 ? days : null,
            chip: c.tr('estate.chip'),
            title: dashboardText(headline['title'], view.space.name),
            line: [
              if (date != null) DateFormat.MMMEd(locale).format(date),
              if (members != null) c.plural('estate.live.residents', members),
            ].join(' · '),
            intro: c.tr('estate.intro'),
          ),
        ),
        const SizedBox(height: 12),
        DesignEntrance(
          order: 1,
          child: SpecialKpiGrid([
            (
              specialMoney(c, view.collected),
              c.plural(
                'estate.kpi.levies',
                view.owing,
                namedArgs: {'target': specialMoney(c, view.target)},
              ),
              TmsIcons.card,
              DesignColor.green,
              () => onTab(EstateTab.levies),
            ),
            (
              passes == null ? '–' : '$passes',
              c.tr('estate.kpi.passes'),
              TmsIcons.key,
              DesignColor.amber,
              () => onTab(EstateTab.passes),
            ),
            (
              '${view.openIssues}',
              c.tr('estate.kpi.issues'),
              TmsIcons.wrench,
              DesignColor.red,
              () => onTab(EstateTab.issues),
            ),
            (
              poll == null
                  ? '–'
                  : lead < 0
                  ? c.tr('estate.live.no_votes')
                  : poll.options[lead],
              poll?.title ?? c.tr('estate.kpi.no_poll'),
              TmsIcons.barChart,
              null,
              () => onTab(EstateTab.poll),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        DesignEntrance(
          order: 2,
          child: SpecialLiveWorkers(data: data, title: 'estate.live.workers'),
        ),
      ],
    );
  }
}
