import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../workspace/presentation/widgets/workspace_vocab.dart';
import '../../../core/services/media_service.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/reports_controller.dart';
import '../domain/report.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'family_performance.dart';

part 'widgets/performance_widgets.dart';
part 'widgets/performance_charts.dart';

class PerformanceScreen extends ConsumerStatefulWidget {
  const PerformanceScreen({super.key});
  @override
  ConsumerState<PerformanceScreen> createState() => _PerformanceScreenState();
}

class _PerformanceScreenState extends ConsumerState<PerformanceScreen> {
  int tab = 0;
  ReportPeriod period = ReportPeriod.thisMonth;

  /// Saves the period's appraisal CSV; the preview opens Profile instead.
  Future<void> _export() async {
    final export = ref.read(exportAppraisalProvider);
    if (export == null) return TmsRoute.profile.open(context);
    final name =
        'appraisal-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv';
    try {
      final saved = await MediaService.saveDocument(
        bytes: await export(period),
        fileName: name,
        mimeType: 'text/csv',
      );
      if (saved != null && mounted) {
        designToast(
          context,
          context.tr('reports.exported', namedArgs: {'name': name}),
        );
      }
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Families see chores, school and points per person, not work metrics.
    if (ref.watch(activeWorkspaceKindProvider) == WorkspaceKind.family) {
      return const FamilyPerformanceScreen();
    }
    final provider = performanceProvider((tab == 1, period));
    final async = ref.watch(provider);
    final data = async.value;
    final locale = context.locale.toString();
    return DesignPage(
      title: workspaceWord(
        context,
        ref.watch(activeWorkspaceKindProvider),
        WorkspaceWord.perf,
        'common.performance',
      ),
      actions: [
        DesignIcon(
          icon: TmsIcons.download,
          label: context.tr('reports.export_appraisal'),
          onPressed: _export,
        ),
      ],
      children: [
        _PerformanceSegments(
          tab: tab,
          onChanged: (i) => setState(() => tab = i),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              for (final p in ReportPeriod.values)
                TmsChip(
                  label: context.tr(
                    'reports.${p.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')}',
                  ),
                  selected: period == p,
                  onTap: () => setState(() => period = p),
                ),
            ],
          ),
        ),
        if (data == null && async.hasError) ...[
          DesignLabel(taskErrorMessage(context, async.error)),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(provider),
          ),
        ] else if (data == null)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          DesignLabel(
            context.tr(
              'reports.compared_with_previous',
              namedArgs: {
                'period':
                    '${DateFormat('d MMM', locale).format(data.from)} – ${DateFormat('d MMM', locale).format(data.to)}',
              },
            ),
          ),
          _PerformanceMetrics(
            team: tab == 1,
            metrics: [
              for (final key
                  in tab == 1
                      ? const [
                          'completed',
                          'on_time_rate',
                          'first_time_right_rate',
                          'average_rounds',
                        ]
                      : const [
                          'completed',
                          'on_time_streak',
                          'on_time_rate',
                          'recurring_compliance',
                          'punctuality',
                          'first_time_right_rate',
                        ])
                ?data.metric(key),
            ].take(4).toList(),
          ),
          if (data.level case final level? when tab == 0) ...[
            _LevelCard(level),
            DesignButton(
              context.tr('reports.badges_history'),
              secondary: true,
              onPressed: () => TmsRoute.profile.open(context),
            ),
          ],
          if (tab == 1) ...[
            if (data.metric('saved_days') case final saved?)
              _SavedDays(saved.value.toDouble()),
            if (data.weekly.isNotEmpty) _WeeklyBars(data.weekly),
            if (data.attention.isNotEmpty) ...[
              DesignTitle(context.tr('reports.needs_attention')),
              DesignSection(
                children: [
                  for (final (title, why) in data.attention)
                    DesignTile(
                      title: title,
                      subtitle: why,
                      icon: TmsIcons.warning,
                    ),
                ],
              ),
            ],
          ],
        ],
        OutlinedButton(
          onPressed: _export,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            foregroundColor: context.foreground,
            side: BorderSide(color: context.outline),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(TmsIcons.download, size: 17),
              const SizedBox(width: 8),
              Text(context.tr('reports.export_appraisal')),
            ],
          ),
        ),
      ],
    );
  }
}
