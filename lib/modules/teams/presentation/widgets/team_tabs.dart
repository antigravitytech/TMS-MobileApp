import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../tasks/application/tasks_controller.dart';
import '../../../tasks/data/tasks_repository.dart';
import '../../../tasks/domain/task.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../../tasks/presentation/widgets/task_labels.dart';
import '../../application/teams_controller.dart';
import '../../domain/team.dart';

part 'team_tabs_more.dart';

/// Shows a team tab's list: loading, an error with retry, empty, or rows.
Widget _list<T>(
  BuildContext context,
  AsyncValue<List<T>> async,
  String empty,
  VoidCallback retry,
  Widget Function(T item) row,
) => switch (async) {
  AsyncValue(value: final items?) when items.isEmpty => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Text(
        empty,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted, fontSize: 13.5),
      ),
    ),
  ),
  AsyncValue(value: final items?) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [for (final i in items) row(i)],
  ),
  AsyncValue(:final error?) => Column(
    spacing: 8,
    children: [
      DesignLabel(taskErrorMessage(context, error)),
      DesignButton(
        context.tr('workspaces.try_again'),
        secondary: true,
        onPressed: retry,
      ),
    ],
  ),
  _ => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  ),
};

Color _status(TaskStatus s) => switch (s) {
  TaskStatus.notStarted => DesignColor.blue,
  TaskStatus.inProgress => DesignColor.purple,
  TaskStatus.submitted => DesignColor.amber,
  TaskStatus.returned => DesignColor.red,
  TaskStatus.completed => DesignColor.green,
  TaskStatus.closed => DesignColor.neutral,
};

class TeamTasksTab extends ConsumerWidget {
  const TeamTasksTab({super.key, required this.teamId});
  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = DateFormat.MMMd(context.locale.toString());
    return _list(
      context,
      ref.watch(teamTasksProvider(teamId)),
      context.tr('teams.detail.no_tasks'),
      () => ref.invalidate(teamTasksProvider(teamId)),
      (TaskItem t) {
        final late = t.due != null && t.due!.isBefore(today);
        final color = _status(t.status);
        final assignee = t.assignee?.name ?? '';
        return DesignCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              ref.read(openedTaskProvider.notifier).open(t);
              TmsRoute.task.open(context);
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                spacing: 12,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          t.title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: taskStatusText(context, t.status),
                                style: TextStyle(color: color),
                              ),
                              if (t.due != null)
                                TextSpan(
                                  text: ' · ${day.format(t.due!)}',
                                  style: TextStyle(
                                    color: late
                                        ? DesignColor.red
                                        : context.muted,
                                  ),
                                ),
                            ],
                          ),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  if (assignee.isNotEmpty)
                    Tooltip(
                      message: assignee,
                      child: DesignAvatar(
                        kitPerson(assignee).$1,
                        color: kitPerson(assignee).$2,
                        size: 30,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class TeamRoutinesTab extends ConsumerWidget {
  const TeamRoutinesTab({super.key, required this.teamId});
  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _list(
    context,
    ref.watch(teamRoutinesProvider(teamId)),
    context.tr('teams.detail.no_routines'),
    () => ref.invalidate(teamRoutinesProvider(teamId)),
    (TeamRoutine r) {
      final pct = r.completion.round();
      final color = pct >= 80
          ? DesignColor.green
          : pct >= 50
          ? DesignColor.amber
          : DesignColor.red;
      final schedule = [
        context.tr('admin.routines.freq.${r.frequency}'),
        if (r.dueTime.isNotEmpty) r.dueTime,
      ].join(' · ');
      return DesignCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 10,
              children: [
                Icon(TmsIcons.repeat, size: 18, color: context.lavender),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      DesignLabel(schedule),
                    ],
                  ),
                ),
                Text(
                  context.tr(
                    r.active ? 'teams.detail.active' : 'teams.detail.paused',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: r.active ? DesignColor.green : context.muted,
                  ),
                ),
              ],
            ),
            Row(
              spacing: 10,
              children: [
                Text(
                  context.tr('teams.detail.completion'),
                  style: TextStyle(color: context.muted, fontSize: 12.5),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    minHeight: 6,
                    color: color,
                    backgroundColor: context.raised,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    NumberFormat.percentPattern(
                      context.locale.toString(),
                    ).format(pct / 100),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
