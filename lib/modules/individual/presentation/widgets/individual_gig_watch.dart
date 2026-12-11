import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../projects/application/project_detail_controller.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/gigs_controller.dart';

/// Opens a gig's own page: overview, work, dates and files.
void openGig(BuildContext context, WorkspaceRecord gig) {
  ProviderScope.containerOf(
    context,
    listen: false,
  ).read(openedProjectProvider.notifier).open(gig.id, gig.title);
  TmsRoute.project.open(context);
}

/// The gig to keep an eye on, with what comes next and its progress.
class IndividualGigWatch extends StatelessWidget {
  const IndividualGigWatch({super.key, required this.gig, required this.onTap});
  final WorkspaceRecord gig;
  final VoidCallback onTap;

  String _line(BuildContext c) {
    final f = gig.fields;
    final day = DateFormat.MMMd(c.locale.toString());
    String when(String key) {
      final d = DateTime.tryParse(f[key] ?? '');
      return d == null ? '' : day.format(d);
    }

    final step = f['next'] ?? '';
    // The promise and forecast come with the preview's gigs.
    if (step.isNotEmpty && when('forecast').isNotEmpty) {
      return c.plural(
        'individual.watch_line',
        int.tryParse(f['lateDays'] ?? '') ?? 0,
        namedArgs: {
          'step': step,
          'forecast': when('forecast'),
          'promised': when('promised'),
        },
      );
    }
    if (step.isNotEmpty) {
      final due = gig.nextDue;
      return due == null
          ? c.tr('individual.watch_next_undated', namedArgs: {'step': step})
          : c.tr(
              'individual.watch_next',
              namedArgs: {'step': step, 'date': day.format(due)},
            );
    }
    return c.tr(
      'individual.watch_progress',
      namedArgs: {'n': '${(gig.tasksDone * 100).round()}'},
    );
  }

  @override
  Widget build(BuildContext c) {
    final risk = gig.atRisk;
    final overdue = gig.overdueTasks;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: KitCard(
          border: risk ? DesignColor.amber.withValues(alpha: .45) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  KitStatus(
                    c.tr(risk ? 'individual.at_risk' : 'individual.on_track'),
                    risk ? KitColor.submitted : KitColor.done,
                  ),
                  if (gig.person.isNotEmpty) KitTag(gig.person),
                  if (overdue > 0)
                    KitStatus(
                      c.plural('individual.watch_overdue', overdue),
                      DesignColor.red,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                gig.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(_line(c), style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 12),
              KitBar(
                value: gig.tasksDone,
                color: risk ? KitColor.submitted : c.lavender,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
