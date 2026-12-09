import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../school/data/school_items.dart';
import '../../../school/presentation/widgets/school_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';

/// Homework card: subject line, title, then Done + photo or its status.
class KidHomeworkCard extends StatelessWidget {
  const KidHomeworkCard({
    super.key,
    required this.work,
    required this.busy,
    required this.onDone,
  });
  final WorkspaceRecord work;
  final bool busy;
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) => KitCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 12,
          children: [
            const KitTile(TmsIcons.book, color: KitColor.progress),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (work.notes.isNotEmpty)
                    Text(
                      work.notes,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  Text(
                    work.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (work.status == WorkspaceStatus.submitted)
          KitPop(
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                KitStatus(context.tr('family.waiting'), KitColor.submitted),
                if (work.points > 0)
                  Text(
                    context.tr(
                      'family.waiting_points',
                      namedArgs: {'n': '${work.points}'},
                    ),
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
              ],
            ),
          )
        else if (work.status == WorkspaceStatus.done)
          Align(
            alignment: Alignment.centerLeft,
            child: KitStatus(
              WorkspaceSection.school.statusLabel(context, work.status),
              KitColor.done,
            ),
          )
        else
          DesignButton(
            context.tr(
              work.fields['photo'] == 'false'
                  ? 'family.finish'
                  : 'family.photo',
            ),
            icon: TmsIcons.camera,
            onPressed: busy ? null : onDone,
          ),
      ],
    ),
  );
}

/// `.reward` line: ticked when affordable, otherwise the points still needed.
class KidRewardRow extends StatelessWidget {
  const KidRewardRow({super.key, required this.reward, required this.points});
  final WorkspaceRecord reward;
  final int points;
  @override
  Widget build(BuildContext context) {
    final r = reward;
    final can = r.points > 0 && points >= r.points;
    return KitCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: can ? DesignColor.amber.withValues(alpha: .55) : null,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${can ? '✓ ' : ''}${r.title}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            context.tr(
              can ? 'family.ask' : 'family.to_go',
              namedArgs: {
                'n': NumberFormat.decimalPattern(
                  context.locale.toString(),
                ).format(r.points - points),
              },
            ),
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
        ],
      ),
    );
  }
}

/// A child's school item and the action allowed by the School API.
class LiveKidSchoolCard extends StatelessWidget {
  const LiveKidSchoolCard({super.key, required this.item, this.onDone});

  final SchoolItem item;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final due = schoolWhen(context, item);
    final status = switch (item.check) {
      SchoolCheck.checked => ('kid_home.checked', KitColor.done),
      SchoolCheck.redo => ('kid_home.sent_back', KitColor.overdue),
      SchoolCheck.none when item.done => ('family.waiting', KitColor.submitted),
      _ => null,
    };
    return KitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              KitTile(schoolIcon(item.type), color: schoolColor(item.type)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.subject.isEmpty
                          ? context.tr('school.type_${item.type}')
                          : item.subject,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (due.isNotEmpty)
                      Text(
                        due,
                        style: TextStyle(fontSize: 12, color: context.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (status case (final key, final color)) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: KitStatus(context.tr(key), color),
            ),
          ],
          if (item.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(item.note, style: TextStyle(color: context.muted)),
          ],
          if (!item.done && item.canMarkDone) ...[
            const SizedBox(height: 12),
            DesignButton(
              context.tr('family.finish'),
              icon: TmsIcons.check,
              onPressed: onDone,
            ),
          ],
        ],
      ),
    );
  }
}
