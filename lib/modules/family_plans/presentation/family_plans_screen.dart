import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/family_plan_controller.dart';
import 'widgets/family_plan_card.dart';
import 'widgets/family_plan_feedback.dart';

class FamilyPlansScreen extends ConsumerWidget {
  const FamilyPlansScreen({super.key, required this.workspace});
  final LocalWorkspace workspace;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final d = ref.watch(familyPlanControllerProvider(workspace.id));
    return Scaffold(
      backgroundColor: const Color(0xff1d1f2a),
      bottomNavigationBar: const WorkspaceNavigation(
        kind: WorkspaceKind.family,
        active: TmsRoute.home,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Row(
                children: [
                  DesignIcon(
                    icon: TmsIcons.chevronBack,
                    label: c.tr('common.back'),
                    onPressed: () => c.router.maybePop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.tr('family_plans.title'),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          c.tr('family_plans.subtitle'),
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: d.refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  children: [
                    if (d.loading)
                      const Center(child: CircularProgressIndicator()),
                    if (d.loadError != null)
                      FamilyPlanNotice(
                        message: c.tr('family_plans.load_error'),
                        label: c.tr('family_plans.retry'),
                        onPressed: d.busy ? null : d.refresh,
                      ),
                    if (d.pending case final pending?)
                      FamilyPlanNotice(
                        message: c.tr('family_plans.partial_save'),
                        label: c.tr('family_plans.finish_setup'),
                        onPressed: d.busy
                            ? null
                            : () async {
                                final error = await d.resume(pending);
                                if (error != null && c.mounted) {
                                  designToast(c, familyPlanError(c, error));
                                }
                              },
                      ),
                    for (final plan in d.plans) ...[
                      FamilyPlanCard(
                        plan: plan,
                        people: d.people,
                        onAction: d.busy || d.loadError != null
                            ? null
                            : (step) async {
                                final error = await d.act(plan, step);
                                if (error != null && c.mounted) {
                                  designToast(c, familyPlanError(c, error));
                                }
                              },
                      ),
                      const SizedBox(height: 20),
                    ],
                    Text(
                      c.tr('family_plans.start').toUpperCase(),
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (var row = 0; row < 3; row++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              for (var col = 0; col < 2; col++)
                                Expanded(
                                  child: FamilyPlanTemplate(
                                    index: row * 2 + col,
                                    onTap: !d.canOpenBuilder
                                        ? null
                                        : () => c.router.pushPath(
                                            Uri(
                                              path: TmsRoute.newFamilyPlan.path,
                                              queryParameters: {
                                                'workspace': workspace.id,
                                                'template':
                                                    ?_templateKeys[row * 2 +
                                                        col],
                                              },
                                            ).toString(),
                                          ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The family template each tile starts from; the last tile is blank.
const _templateKeys = ['trip', 'birthday', 'term', 'move', 'festive', null];

/// The catalog prefix for each tile's title and description.
const _tileKeys = ['trip', 'bday', 'term', 'move', 'xmas', 'blank'];

class FamilyPlanTemplate extends StatelessWidget {
  const FamilyPlanTemplate({
    super.key,
    required this.index,
    required this.onTap,
  });
  final int index;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) {
    final color = [
      DesignColor.blue,
      DesignColor.red,
      DesignColor.amber,
      DesignColor.teal,
      DesignColor.green,
      DesignColor.purple,
    ][index];
    return Material(
      color: c.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: c.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 164),
          child: Stack(
            children: [
              if (index != 5)
                Positioned(
                  right: -20,
                  bottom: -24,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: .16),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: index == 5
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  mainAxisAlignment: index == 5
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    if (index == 5) const SizedBox(width: double.infinity),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: color.withValues(alpha: .25)),
                      ),
                      child: Icon(
                        [
                          TmsIcons.map,
                          TmsIcons.birthday,
                          TmsIcons.school,
                          TmsIcons.home,
                          TmsIcons.christmas,
                          TmsIcons.add,
                        ][index],
                        color: color,
                        size: 21,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      c.tr('family_plans.${_tileKeys[index]}.title'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (index != 5) ...[
                      const SizedBox(height: 6),
                      Text(
                        c.tr('family_plans.${_tileKeys[index]}.description'),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
