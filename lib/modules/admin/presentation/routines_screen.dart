import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/admin_controller.dart';
import '../domain/admin.dart';
import 'widgets/admin_ui.dart';
import 'widgets/routine_editor.dart';
import 'widgets/routine_logs_sheet.dart';

enum _Filter { all, active, paused }

/// Recurring reports and tasks, and who logged them.
class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});
  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  var _filter = _Filter.all;

  bool _matches(Routine r) => switch (_filter) {
    _Filter.all => true,
    _Filter.active => r.active,
    _Filter.paused => !r.active,
  };

  Future<void> _toggle(Routine r, bool active) async {
    try {
      await ref.read(routinesProvider.notifier).setActive(r, active);
      if (mounted) {
        designToast(
          context,
          context.tr(
            active ? 'admin.routines.resumed' : 'admin.routines.paused',
          ),
        );
      }
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(routinesProvider);
    final manage = ref.watch(canManageWorkspaceProvider);
    final routines = async.value;
    return DesignPage(
      title: context.tr('admin.routines.title'),
      actions: [
        if (manage && routines != null)
          AdminAddButton(
            tooltip: context.tr('admin.routines.new'),
            onPressed: () => showRoutineEditor(context),
          ),
      ],
      children: [
        DesignLabel(context.tr('admin.routines.intro')),
        if (routines == null && !async.hasError)
          const AdminLoading()
        else if (routines == null)
          AdminError(
            message: taskErrorMessage(context, async.error),
            onRetry: () => ref.invalidate(routinesProvider),
          )
        else ...[
          TmsChipRow(
            padding: 0,
            children: [
              for (final f in _Filter.values)
                TmsChip(
                  label: context.tr('admin.routines.filters.${f.name}'),
                  selected: _filter == f,
                  count: routines
                      .where(
                        (r) => switch (f) {
                          _Filter.all => true,
                          _Filter.active => r.active,
                          _Filter.paused => !r.active,
                        },
                      )
                      .length,
                  onTap: () => setState(() => _filter = f),
                ),
            ],
          ),
          if (!routines.any(_matches))
            DesignEmpty(
              context.tr('common.nothing_here'),
              context.tr('admin.routines.empty'),
              icon: TmsIcons.report,
            ),
          for (final r in routines.where(_matches))
            _RoutineCard(
              key: ValueKey(r.id),
              routine: r,
              manage: manage,
              onToggle: (v) => _toggle(r, v),
            ),
        ],
      ],
    );
  }
}

/// "Working days · 5:00 PM".
String routineSchedule(BuildContext context, Routine r) {
  final parts = r.dueTime.split(':');
  final time = DateFormat.jm(context.locale.toString()).format(
    DateTime(
      2024,
      1,
      1,
      int.tryParse(parts.first) ?? 0,
      int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
    ),
  );
  final day = r.weekday == null
      ? ''
      : DateFormat.EEEE(context.locale.toString()).format(
          DateTime(
            2024,
            1,
            1 + routineWeekdays.indexOf(r.weekday!).clamp(0, 6),
          ),
        );
  return context.tr(
    'admin.routines.schedule.${r.frequency.name}',
    namedArgs: {'time': time, 'day': day},
  );
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    super.key,
    required this.routine,
    required this.manage,
    required this.onToggle,
  });
  final Routine routine;
  final bool manage;
  final ValueChanged<bool> onToggle;
  @override
  Widget build(BuildContext context) {
    final r = routine;
    final who = switch (r.scope) {
      RoutineScope.all => context.tr('admin.routines.everyone'),
      RoutineScope.team => r.teamName,
      RoutineScope.person => r.userName,
    };
    final report = r.kind == RoutineKind.report;
    final color = report ? DesignColor.purple : DesignColor.teal;
    return Opacity(
      opacity: r.active ? 1 : .62,
      child: DesignCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    report ? TmsIcons.report : TmsIcons.history,
                    size: 20,
                    color: color,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        r.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      DesignLabel(routineSchedule(context, r)),
                      DesignLabel(
                        [
                          who,
                          context.plural(
                            'admin.routines.members',
                            r.memberCount,
                          ),
                        ].where((s) => s.isNotEmpty).join(' · '),
                      ),
                    ],
                  ),
                ),
                if (manage)
                  Switch.adaptive(
                    value: r.active,
                    activeThumbColor: DesignColor.purple,
                    onChanged: onToggle,
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                KitTag(context.tr('admin.routines.kind.${r.kind.name}')),
                if (r.completionRate case final pct?)
                  KitTag(
                    context.tr(
                      'admin.routines.completion',
                      namedArgs: {'pct': pct.round().toString()},
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
                spacing: 8,
                children: [
                  if (manage) ...[
                    Expanded(
                      child: KitMiniButton(
                        context.tr('admin.routines.logs'),
                        onPressed: () => showRoutineLogs(context, r),
                      ),
                    ),
                    Expanded(
                      child: KitMiniButton(
                        context.tr('admin.routines.edit'),
                        primary: true,
                        onPressed: () => showRoutineEditor(context, routine: r),
                      ),
                    ),
                  ] else
                    Expanded(
                      child: KitMiniButton(
                        context.tr('admin.routines.open_summaries'),
                        onPressed: () => TmsRoute.reports.open(context),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
