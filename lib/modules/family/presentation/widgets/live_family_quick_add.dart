import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/quick_dial.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/family_quick_add.dart';

void openFamilyQuickAdd(BuildContext context, FamilyQuickKind kind) {
  // A task opens the family "What needs doing?" form, as on the web.
  if (kind == FamilyQuickKind.task) {
    TmsRoute.newTask.open(context);
    return;
  }
  context.router.pushPath(
    Uri(
      path: TmsRoute.familyTask.path,
      queryParameters: {'type': kind.name},
    ).toString(),
  );
}

class LiveFamilyQuickAdd extends StatelessWidget {
  const LiveFamilyQuickAdd({super.key});

  @override
  Widget build(BuildContext context) => QuickDialFab<FamilyQuickKind>(
    tooltip: context.tr('workspace_quick_add.label'),
    closeLabel: context.tr('common.back'),
    eyebrow: context.tr('workspace_quick_add.label'),
    title: context.tr('workspace_quick_add.family_heading'),
    items: (context) => [
      for (final (kind, icon, color) in const [
        (FamilyQuickKind.task, TmsIcons.checkSquare, DesignColor.green),
        (FamilyQuickKind.bill, TmsIcons.receipt, DesignColor.rose),
        (FamilyQuickKind.shopping, TmsIcons.shoppingCart, DesignColor.teal),
        (FamilyQuickKind.errand, TmsIcons.shoppingBag, DesignColor.purple),
        (FamilyQuickKind.school, TmsIcons.school, DesignColor.blue),
        (FamilyQuickKind.chore, TmsIcons.shoppingBag, DesignColor.amber),
      ])
        QuickDialItem(
          label: context.tr(kind.label),
          icon: icon,
          color: color,
          value: kind,
        ),
    ],
    onSelected: (kind) => openFamilyQuickAdd(context, kind),
  );
}

class LiveFamilyShortcuts extends StatelessWidget {
  const LiveFamilyShortcuts({super.key});

  @override
  Widget build(BuildContext context) => Row(
    spacing: 4,
    children: [
      for (final (label, icon, color, onTap) in [
        (
          'dashboard.add_task',
          TmsIcons.add,
          DesignColor.purple,
          () => openFamilyQuickAdd(context, FamilyQuickKind.task),
        ),
        (
          'family_home.calendar',
          TmsIcons.calendarMonth,
          DesignColor.blue,
          () => TmsRoute.calendar.open(context),
        ),
        (
          'family_reference.new_plan',
          TmsIcons.calendar,
          DesignColor.amber,
          () => WorkspaceSection.plans.open(context),
        ),
        (
          'more.tools.shopping',
          TmsIcons.shoppingCart,
          DesignColor.teal,
          () => WorkspaceSection.shopping.open(context),
        ),
      ])
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: .25)),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr(label),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}
