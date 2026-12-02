import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../../../router/tms_routes.dart';
import '../application/school_controller.dart';
import '../data/school_items.dart';
import '../../../shared/kit/kit.dart';
import 'widgets/school_widgets.dart';
import 'widgets/school_add_sheet.dart';

class SchoolScreen extends ConsumerWidget {
  const SchoolScreen({super.key, required this.workspace});
  final LocalWorkspace workspace;
  Future<void> feedback(BuildContext c, Future<bool> result, String key) async {
    final ok = await result;
    if (c.mounted) designToast(c, c.tr(ok ? key : 'workspaces.try_again'));
  }

  /// "Do it again", with an optional note for the child.
  Future<void> redo(BuildContext c, SchoolController d, SchoolItem item) async {
    final note = await askSchoolRedoNote(c);
    if (note == null || !c.mounted) return;
    await feedback(
      c,
      d.reviewItem(item, approve: false, note: note),
      'school.returned',
    );
  }

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final d = ref.watch(schoolControllerProvider(workspace.id));
    final visible = d.visible;
    final open = visible.where((r) => !r.done).toList();
    return Scaffold(
      backgroundColor: c.background,
      bottomNavigationBar: WorkspaceNavigation(
        kind: WorkspaceKind.family,
        active: TmsRoute.workspacePlan,
        section: WorkspaceSection.school,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Opened from More rather than the tab bar.
                      if (TabsRouterScope.of(c) == null) ...[
                        DesignIcon(
                          icon: TmsIcons.chevronBack,
                          label: c.tr('common.back'),
                          onPressed: () => kitBack(c),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspace.name,
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.tr('school.title'),
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox.square(
                        dimension: 44,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: DesignColor.purple,
                            foregroundColor: DesignColor.ink,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          tooltip: c.tr('school.add'),
                          onPressed: () => showSchoolAdd(c, d),
                          icon: const Icon(TmsIcons.add),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    c.tr('school.intro'),
                    style: TextStyle(color: c.muted, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 10,
                      children: [
                        SchoolChildChip(
                          name: c.tr('family.everyone'),
                          initials: kitPerson(
                            d.head.isEmpty ? workspace.name : d.head,
                          ).$1,
                          color: DesignColor.teal,
                          selected: d.child.isEmpty,
                          onTap: () => d.select(''),
                        ),
                        for (final child in d.children)
                          SchoolChildChip(
                            name: child.name.split(' ').first,
                            initials: kitPerson(child.name).$1,
                            color: kitPerson(child.name).$2,
                            selected: d.child == child.name,
                            onTap: () => d.select(child.name),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (d.loading || d.loadFailed)
              Expanded(
                child: Center(
                  child: d.loading
                      ? const CircularProgressIndicator()
                      : DesignButton(
                          c.tr('workspaces.try_again'),
                          onPressed: d.load,
                        ),
                ),
              )
            else
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        for (var i = 0; i < 4; i++)
                          Expanded(
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 100),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.panel,
                                border: Border.all(color: c.outline),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${[open.where((r) => r.type == 'hw').length, d.checks.length, open.where((r) => r.group == 'od').length, open.where((r) => r.group == 'wk').length][i]}',
                                    style: TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w700,
                                      color: [
                                        c.foreground,
                                        c.lavender,
                                        DesignColor.red,
                                        DesignColor.amber,
                                      ][i],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    c.tr(
                                      [
                                        'school.assignments',
                                        'school.waiting',
                                        'school.overdue',
                                        'school.this_week',
                                      ][i],
                                    ),
                                    style: TextStyle(
                                      fontSize: 10,
                                      height: 1.3,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (final check in d.checks) ...[
                      SchoolReview(
                        key: ValueKey(check.id),
                        item: check,
                        onApprove: () => feedback(
                          c,
                          d.reviewItem(check, approve: true),
                          'school.approved',
                        ),
                        onRedo: () => redo(c, d, check),
                      ),
                      const SizedBox(height: 10),
                    ],
                    for (final group in ['od', 'wk', 'later'])
                      if (visible.any((r) => r.group == group)) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 6),
                          child: Row(
                            children: [
                              Text(
                                c.tr('school.group_$group').toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  color: group == 'od'
                                      ? DesignColor.red
                                      : c.muted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              CircleAvatar(
                                radius: 10,
                                backgroundColor: c.raised,
                                child: Text(
                                  '${open.where((r) => r.group == group).length}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final (i, item)
                            in visible.where((r) => r.group == group).indexed)
                          Padding(
                            key: ValueKey(item.id),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DesignEntrance(
                              order: i,
                              child: SchoolItemCard(
                                item: item,
                                onToggle: () => feedback(
                                  c,
                                  d.toggle(item),
                                  'school.updated',
                                ),
                              ),
                            ),
                          ),
                      ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
