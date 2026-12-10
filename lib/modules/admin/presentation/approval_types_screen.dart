import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../domain/admin.dart';
import 'widgets/admin_ui.dart';

enum _Level { yes, no, some }

/// Each permission: its key, whether it has a note, and the owner, admin
/// and member levels.
const _permissions = <(String, bool, List<_Level>)>[
  ('settings', false, [_Level.yes, _Level.yes, _Level.no]),
  ('invite', true, [_Level.yes, _Level.yes, _Level.no]),
  ('deactivate', false, [_Level.yes, _Level.yes, _Level.no]),
  ('teams', false, [_Level.yes, _Level.yes, _Level.no]),
  ('projects', true, [_Level.yes, _Level.yes, _Level.yes]),
  ('tasks', false, [_Level.yes, _Level.yes, _Level.yes]),
  ('approve', true, [_Level.some, _Level.some, _Level.some]),
  ('dashboard', false, [_Level.yes, _Level.yes, _Level.no]),
  ('confidential', true, [_Level.some, _Level.some, _Level.some]),
  ('delete', true, [_Level.some, _Level.no, _Level.no]),
];

const _rules = [
  ('project', TmsIcons.work, DesignColor.purple),
  ('team', TmsIcons.groups, DesignColor.teal),
  ('standalone', TmsIcons.person, DesignColor.blue),
  ('self', TmsIcons.shieldTick, DesignColor.amber),
];

/// Who approves what, and what each role can do. Built-in rules.
class ApprovalTypesScreen extends StatelessWidget {
  const ApprovalTypesScreen({super.key});
  @override
  Widget build(BuildContext context) => DesignPage(
    title: context.tr('admin.approvals.title'),
    children: [
      DesignLabel(context.tr('admin.approvals.intro')),
      for (final (key, icon, color) in _rules)
        DesignCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      context.tr('admin.approvals.rules.$key'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    DesignLabel(
                      context.tr('admin.approvals.rules.${key}_body'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DesignTitle(context.tr('admin.approvals.roles')),
      ),
      DesignCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(child: SizedBox()),
                for (final role in MemberRole.values)
                  SizedBox(
                    width: 58,
                    child: Center(child: MemberRoleTag(role: role)),
                  ),
              ],
            ),
            for (final (key, note, levels) in _permissions) ...[
              Divider(height: 18, color: context.outline),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          context.tr('admin.approvals.perm.$key'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (note)
                          Text(
                            context.tr('admin.approvals.perm.${key}_note'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: context.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final level in levels)
                    SizedBox(
                      width: 58,
                      child: Tooltip(
                        message: context.tr(
                          'admin.approvals.level.${level.name}',
                        ),
                        child: Icon(
                          switch (level) {
                            _Level.yes => TmsIcons.checkCircleFilled,
                            _Level.no => TmsIcons.removeCircle,
                            _Level.some => TmsIcons.warning,
                          },
                          size: 18,
                          color: switch (level) {
                            _Level.yes => DesignColor.green,
                            _Level.no => context.muted,
                            _Level.some => DesignColor.amber,
                          },
                          semanticLabel: context.tr(
                            'admin.approvals.level.${level.name}',
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final (level, icon, color) in [
            (_Level.yes, TmsIcons.checkCircleFilled, DesignColor.green),
            (_Level.some, TmsIcons.warning, DesignColor.amber),
            (_Level.no, TmsIcons.removeCircle, context.muted),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                Icon(icon, size: 14, color: color),
                Text(
                  context.tr('admin.approvals.level.${level.name}'),
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
