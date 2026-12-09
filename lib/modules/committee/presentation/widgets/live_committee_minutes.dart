import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';

class LiveCommitteeMinutes extends StatelessWidget {
  const LiveCommitteeMinutes({
    super.key,
    required this.minutes,
    required this.onAdd,
  });

  final List<WorkspaceRecord> minutes;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final date = DateFormat.yMMMd(locale);
    final number = NumberFormat.decimalPattern(locale);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        specialIntro(context, 'committee.minutes_intro'),
        if (minutes.isEmpty) const SpecialEmpty('minutes'),
        for (final entry in minutes)
          Padding(
            key: ValueKey(entry.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: KitCard(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entry.date case final posted?)
                    Text(
                      date.format(posted.toLocal()),
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  Text(entry.title),
                  if (entry.notes.isNotEmpty && entry.notes != entry.title)
                    Text(entry.notes),
                  if (int.tryParse(entry.fields['read'] ?? '') case final read?)
                    Text(switch (int.tryParse(entry.fields['of'] ?? '')) {
                      final total? => context.tr(
                        'specials.read_by',
                        namedArgs: {
                          'n': number.format(read),
                          'total': number.format(total),
                        },
                      ),
                      _ => context.plural(
                        'committee.live.minutes_read',
                        read,
                        namedArgs: {'n': number.format(read)},
                      ),
                    }, style: TextStyle(fontSize: 12, color: context.muted)),
                ],
              ),
            ),
          ),
        DesignButton(
          context.tr('committee.live.post_minutes'),
          secondary: true,
          onPressed: onAdd,
        ),
      ],
    );
  }
}
