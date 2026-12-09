import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/special_actions.dart';
import 'special_compose.dart';

/// Notices tab: post to everyone, then each notice with how many read it.
class SpecialNotices extends ConsumerWidget {
  const SpecialNotices({
    super.key,
    required this.workspaceId,
    required this.notices,
    this.members = 0,
    this.composer,
    this.intro = 'specials.notices_intro',
    this.onRemove,
  });
  final String workspaceId;

  /// Notices, newest first.
  final List<WorkspaceRecord> notices;
  final int members;
  final Widget? composer;
  final String intro;

  /// Removes a notice; shows a delete button on each when given.
  final ValueChanged<WorkspaceRecord>? onRemove;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final live = composer != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        Text(c.tr(intro), style: TextStyle(fontSize: 13.5, color: c.muted)),
        const SizedBox(height: 12),
        composer ??
            SpecialCompose(
              hint: c.tr('specials.notice_hint'),
              action: c.tr('specials.post'),
              footnote: c.tr('specials.goes_to', namedArgs: {'n': '$members'}),
              onSend: (text) async {
                final done = c.tr('specials.notice_posted');
                final failed = c.tr('workspaces.try_again');
                final ok = await ref
                    .read(specialActionsProvider(workspaceId))
                    .postNotice(text);
                if (c.mounted) designToast(c, ok ? done : failed);
                return ok;
              },
            ),
        const SizedBox(height: 12),
        if (live && notices.isEmpty) const SpecialEmpty('notices'),
        for (final (i, n) in notices.indexed)
          Padding(
            key: ValueKey(n.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: DesignEntrance(
              order: i,
              child: KitCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 10,
                      children: [
                        const KitTile(
                          TmsIcons.announcement,
                          color: DesignColor.amber,
                          size: 34,
                        ),
                        Expanded(
                          child: Text(
                            switch (n.date) {
                              final date? => DateFormat.MMMEd(
                                c.locale.toString(),
                              ).add_jm().format(date),
                              null => '',
                            },
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ),
                        if (onRemove case final remove?)
                          IconButton(
                            tooltip: c.tr('workspaces.remove'),
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(TmsIcons.delete, size: 17),
                            onPressed: () => remove(n),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      n.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    ?_readStats(c, n),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget? _readStats(BuildContext c, WorkspaceRecord notice) {
    final read = int.tryParse(notice.fields['read'] ?? '');
    final total = composer == null
        ? members
        : int.tryParse(notice.fields['of'] ?? '');
    if (total == null || (composer != null && (read == null || read > total))) {
      return null;
    }
    final count = read ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: KitBar(
              value: total == 0 ? 0 : count / total,
              color: const Color(0xff2bb3a3),
            ),
          ),
          Text(
            c.tr(
              'specials.read_by',
              namedArgs: {'n': '$count', 'total': '$total'},
            ),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ],
      ),
    );
  }
}
