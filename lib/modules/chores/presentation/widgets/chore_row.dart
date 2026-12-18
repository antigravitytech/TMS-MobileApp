import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_avatar.dart';

/// A chore: tick, title, who and when, points and progress.
class ChoreRow extends StatelessWidget {
  const ChoreRow({
    super.key,
    required this.chore,
    required this.onToggle,
    required this.onStart,
    this.photo,
  });
  final WorkspaceRecord chore;

  /// The assignee's profile photo, when they set one.
  final String? photo;
  final VoidCallback onToggle;

  /// Long press starts the chore, or puts a started one back to do.
  final VoidCallback onStart;
  @override
  Widget build(BuildContext c) {
    final done = chore.status == WorkspaceStatus.done;
    final dueKey = chore.fields['dueKey'];
    final date = chore.date;
    final due = dueKey != null
        ? c.tr('chores.dues.$dueKey')
        : chore.fields['due'] ??
              (date == null
                  ? ''
                  : DateFormat.MMMd(c.locale.toString()).format(date));
    return GestureDetector(
      onLongPress: done ? null : onStart,
      child: Semantics(
        onLongPressHint: done
            ? null
            : c.tr(
                chore.status == WorkspaceStatus.inProgress
                    ? 'chores.back_to_do_hint'
                    : 'chores.start_hint',
              ),
        child: KitCard(
          padding: const EdgeInsets.all(14),
          radius: 20,
          color: done
              ? Color.alphaBlend(KitColor.done.withValues(alpha: .08), c.panel)
              : null,
          border: done ? KitColor.done.withValues(alpha: .3) : null,
          child: Row(
            spacing: 12,
            children: [
              KitTick(
                on: done,
                label: c.tr(done ? 'chores.mark_not_done' : 'chores.mark_done'),
                onTap: onToggle,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: done ? .55 : 1,
                      child: Text(
                        chore.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
                          decorationColor: KitColor.tick,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      spacing: 6,
                      children: [
                        TmsAvatar(name: chore.person, photo: photo, size: 28),
                        Flexible(
                          child: Text(
                            [
                              chore.person,
                              due,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 6,
                children: [
                  if (chore.points > 0) KitPoints(chore.points),
                  if (chore.status == WorkspaceStatus.inProgress)
                    KitStatus(c.tr('chores.in_progress'), KitColor.progress),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
