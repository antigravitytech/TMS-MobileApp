import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../../shared/widgets/tms_stat_grid.dart';
import '../../rewards/application/rewards_controller.dart';
import '../../rewards/presentation/widgets/rewards_widgets.dart';
import '../../tasks/application/individual_task_extras.dart'
    show activeWorkspaceIdProvider;

/// Performance for families, like the web's "How everyone is doing":
/// the star of the week, the week in four numbers, a points board and
/// everyone's chores and school, with a cheer. No work metrics.
class FamilyPerformanceScreen extends ConsumerWidget {
  const FamilyPerformanceScreen({super.key});

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final id = ref.watch(activeWorkspaceIdProvider) ?? '';
    final view = ref.watch(rewardsViewProvider(id));
    final cheered = ref.watch(
      rewardsControllerProvider(id).select((s) => s.cheered),
    );
    final actions = ref.read(rewardsControllerProvider(id).notifier);
    final stats = view.stats;
    return DesignPage(
      title: c.tr('performance.family.title'),
      children: [
        if (view.loading)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (view.error != null)
          DesignEmpty(c.tr('common.nothing_here'), c.tr('workspaces.try_again'))
        else ...[
          if (view.people.any((p) => p.points > 0))
            DesignEntrance(child: RewardsPodium(people: view.people)),
          TmsStatGrid(
            stats: [
              (
                count: stats.chores,
                label: c.tr('rewards.kpi.chores_done'),
                icon: TmsIcons.checkSquare,
                color: DesignColor.green,
              ),
              (
                count: stats.school,
                label: c.tr('rewards.kpi.school_checked'),
                icon: TmsIcons.book,
                color: DesignColor.blue,
              ),
              (
                count: stats.overdue,
                label: c.tr('rewards.kpi.overdue'),
                icon: TmsIcons.alarm,
                color: DesignColor.red,
              ),
              (
                count: stats.streak,
                label: c.tr('rewards.kpi.streak'),
                icon: TmsIcons.flame,
                color: DesignColor.amber,
              ),
            ],
          ),
          if (view.people.isNotEmpty) _PointsBoard(people: view.people),
          Text(
            c.tr('rewards.everyone').toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
              color: c.muted,
            ),
          ),
          KitList(
            children: [
              for (final (i, p) in view.people.indexed)
                RewardsPersonRow(
                  rank: i + 1,
                  person: p,
                  cheered: cheered.contains(p.name),
                  onCheer: () {
                    if (actions.cheer(p.name)) {
                      designToast(
                        c,
                        c.tr(
                          'rewards.cheer_toast',
                          namedArgs: {'name': p.name},
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Everyone ranked by points, each with a bar scaled to the leader.
class _PointsBoard extends StatelessWidget {
  const _PointsBoard({required this.people});
  final List<BoardPerson> people;

  @override
  Widget build(BuildContext context) {
    final most = people.fold(1, (m, p) => p.points > m ? p.points : m);
    final format = NumberFormat.decimalPattern(context.locale.toString());
    return KitCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            context.tr('performance.family.points_board'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          for (final (i, p) in people.indexed)
            Semantics(
              container: true,
              label: context.tr(
                'performance.family.board_row',
                namedArgs: {
                  'rank': '${i + 1}',
                  'name': p.name,
                  'points': format.format(p.points),
                },
              ),
              excludeSemantics: true,
              child: Row(
                spacing: 10,
                children: [
                  SizedBox(
                    width: 16,
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: i == 0 && p.points > 0
                            ? DesignColor.amber
                            : context.muted,
                      ),
                    ),
                  ),
                  DesignAvatar(
                    kitPerson(p.name).$1,
                    size: 26,
                    color: kitPerson(p.name).$2,
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: p.points / most),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 700),
                        curve: DesignMotion.curve,
                        builder: (_, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 8,
                          backgroundColor: context.raised,
                          color: i == 0
                              ? DesignColor.amber
                              : DesignColor.purple,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      format.format(p.points),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
