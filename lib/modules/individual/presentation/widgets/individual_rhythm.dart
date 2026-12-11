import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../profile/application/profile_controller.dart';
import '../../../profile/domain/profile.dart';

class IndividualRhythm extends ConsumerWidget {
  const IndividualRhythm({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final history = ref.watch(profileStreakHistoryProvider);
    final number = NumberFormat.decimalPattern(context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(child: DesignTitle(context.tr('individual.rhythm'))),
            TextButton(
              onPressed: () => TmsRoute.performance.open(context),
              child: Text(
                context.tr('common.performance'),
                style: TextStyle(color: context.lavender),
              ),
            ),
          ],
        ),
        KitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (profile.value case final summary?)
                Row(
                  spacing: 12,
                  children: [
                    const Icon(TmsIcons.flame, color: DesignColor.amber),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DesignTitle(
                            context.plural(
                              'individual.approval_streak',
                              summary.streak,
                              args: [number.format(summary.streak)],
                            ),
                          ),
                          DesignLabel(
                            context.tr(
                              'individual.rhythm_level',
                              namedArgs: {
                                'level': number.format(summary.level),
                                'points': number.format(summary.points),
                                'remaining': number.format(
                                  summary.pointsToNextLevel,
                                ),
                                'next_level': number.format(summary.level + 1),
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else if (profile.hasError)
                DesignLabel(context.tr('individual.rhythm_unavailable')),
              if (history.value case final days?)
                _RhythmWeek(days)
              else if (history.hasError)
                DesignLabel(context.tr('profile.streak_history_unavailable')),
              if ((profile.isLoading && !profile.hasValue) ||
                  (history.isLoading && !history.hasValue))
                const LinearProgressIndicator(),
              if (profile.hasError || history.hasError)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () {
                      if (profile.hasError) ref.invalidate(profileProvider);
                      if (history.hasError) {
                        ref.invalidate(profileStreakHistoryProvider);
                      }
                    },
                    child: Text(context.tr('workspaces.try_again')),
                  ),
                ),
            ],
          ),
        ),
        // Collaborators is where people and clients are invited.
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => TmsRoute.collaborators.open(context),
            child: KitCard(
              color: context.dark
                  ? const Color(0xff2a2846)
                  : context.lavender.withValues(alpha: .10),
              child: Row(
                spacing: 12,
                children: [
                  const KitTile(TmsIcons.people),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DesignTitle(context.tr('individual.invite_title')),
                        DesignLabel(context.tr('individual.invite_body')),
                      ],
                    ),
                  ),
                  Icon(TmsIcons.chevronNext, size: 18, color: context.muted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RhythmWeek extends StatelessWidget {
  const _RhythmWeek(this.days);

  final List<StreakDay> days;

  @override
  Widget build(BuildContext context) {
    final today = profileCalendarDay(DateTime.now());
    final monday = today.subtract(
      Duration(days: today.weekday - DateTime.monday),
    );
    final approvals = {for (final day in days) day.date: day.count};
    final locale = context.locale.toString();
    final dateFormat = DateFormat.MMMEd(locale);
    final weekdayFormat = DateFormat.E(locale);
    final numbers = NumberFormat.decimalPattern(locale);
    Widget cell(DateTime date) {
      final count = approvals[date] ?? 0;
      final upcoming = date.isAfter(today);
      final active = !upcoming && count > 0;
      return Tooltip(
        message: upcoming
            ? context.tr(
                'individual.rhythm_future_day',
                namedArgs: {'day': dateFormat.format(date)},
              )
            : context.plural(
                'profile.streak_day_approvals',
                count,
                namedArgs: {
                  'date': dateFormat.format(date),
                  'count': numbers.format(count),
                },
              ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          decoration: BoxDecoration(
            color: active ? DesignColor.green : context.raised,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            weekdayFormat.format(date),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? DesignColor.ink : context.muted,
            ),
          ),
        ),
      );
    }

    return Row(
      spacing: 6,
      children: [
        for (var i = 0; i < 5; i++)
          Expanded(child: cell(monday.add(Duration(days: i)))),
      ],
    );
  }
}
