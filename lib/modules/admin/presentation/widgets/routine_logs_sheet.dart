import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';
import 'admin_ui.dart';

Future<void> showRoutineLogs(BuildContext context, Routine routine) =>
    designSheet<void>(
      context,
      title: context.tr(
        'admin.routines.logs_title',
        namedArgs: {'name': routine.title},
      ),
      builder: (_) => _RoutineLogs(routine: routine),
    );

Color _cellColor(RoutineCell cell) => switch (cell) {
  RoutineCell.logged || RoutineCell.reviewed => DesignColor.green,
  RoutineCell.late => DesignColor.amber,
  RoutineCell.waiting => DesignColor.blue,
  RoutineCell.missing => DesignColor.red,
};

IconData _cellIcon(RoutineCell cell) => switch (cell) {
  RoutineCell.reviewed => TmsIcons.checkDouble,
  RoutineCell.logged => TmsIcons.check,
  RoutineCell.late => TmsIcons.clock,
  RoutineCell.waiting => TmsIcons.dot,
  RoutineCell.missing => TmsIcons.close,
};

class _RoutineLogs extends ConsumerWidget {
  const _RoutineLogs({required this.routine});
  final Routine routine;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(routineLogsProvider(routine));
    final logs = async.value;
    if (logs == null && !async.hasError) return const AdminLoading();
    if (logs == null) {
      return AdminError(
        message: taskErrorMessage(context, async.error),
        onRetry: () => ref.invalidate(routineLogsProvider(routine)),
      );
    }
    final day = DateFormat('d MMM', context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        DesignLabel(context.tr('admin.routines.logs_hint')),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final cell in RoutineCell.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  Icon(_cellIcon(cell), size: 14, color: _cellColor(cell)),
                  Text(
                    context.tr('admin.routines.cell.${cell.name}'),
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ],
              ),
          ],
        ),
        if (logs.rows.isEmpty)
          DesignEmpty(
            context.tr('common.nothing_here'),
            context.tr('admin.routines.no_people'),
          )
        else
          DesignCard(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const FixedColumnWidth(48),
                columnWidths: const {0: FixedColumnWidth(140)},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    children: [
                      const SizedBox(),
                      for (final d in logs.dates)
                        Text(
                          day.format(d),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.muted,
                          ),
                        ),
                    ],
                  ),
                  for (final row in logs.rows)
                    TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            spacing: 8,
                            children: [
                              DesignAvatar(
                                kitPerson(row.name).$1,
                                color: kitPerson(row.name).$2,
                                size: 26,
                              ),
                              Expanded(
                                child: Text(
                                  row.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final cell in row.cells)
                          Tooltip(
                            message: context.tr(
                              'admin.routines.cell.${cell.name}',
                            ),
                            child: Center(
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: _cellColor(
                                    cell,
                                  ).withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(
                                  _cellIcon(cell),
                                  size: 15,
                                  color: _cellColor(cell),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        if (routine.kind == RoutineKind.report)
          DesignButton(
            context.tr('admin.routines.open_summaries'),
            secondary: true,
            icon: TmsIcons.report,
            onPressed: () {
              Navigator.pop(context);
              TmsRoute.reports.open(context);
            },
          ),
      ],
    );
  }
}
