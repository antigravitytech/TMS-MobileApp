import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/kit/kit.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../reports/application/reports_controller.dart';
import '../../../reports/domain/report.dart';
import 'special_hero.dart';

/// The live "N of M sent today's summary" card. The count comes with Home
/// (`team`); names and blockers come from the Reports team view, so the
/// faces appear once it has loaded. Hidden when nobody has a routine.
class SpecialLiveWorkers extends ConsumerWidget {
  const SpecialLiveWorkers({
    super.key,
    required this.data,
    required this.title,
  });

  final LiveHomeData data;

  /// Copy key taking `submitted` and `total`, in the community's words.
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = data.rows('team');
    if (team.isEmpty) return const SizedBox.shrink();
    final submitted = team.where((row) => row['submitted'] == true).length;
    final reports = ref.watch(teamReportsProvider).value;
    final people = [
      for (final p in reports?.people ?? const <TeamReport>[])
        if (p.name.trim().isNotEmpty) p,
    ]..sort((a, b) => (b.sent ? 1 : 0).compareTo(a.sent ? 1 : 0));
    final blockers = reports?.blockers ?? 0;
    final format = NumberFormat.decimalPattern(context.locale.toString());
    return SpecialWorkersCard(
      title: context.tr(
        title,
        namedArgs: {
          'submitted': format.format(submitted),
          'total': format.format(team.length),
        },
      ),
      blockers: blockers > 0
          ? context.plural('home.blockers_raised', blockers)
          : null,
      faces: [for (final p in people.take(2)) kitPerson(p.name)],
      extra: people.length > 2 ? people.length - 2 : 0,
    );
  }
}
