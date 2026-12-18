import 'package:auto_route/auto_route.dart';
import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../../shared/kit/kit_burst.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/chores_controller.dart';
import 'widgets/chore_add_sheet.dart';
import 'widgets/chore_row.dart';

class ChoresScreen extends ConsumerStatefulWidget {
  const ChoresScreen({super.key, required this.workspace});
  final LocalWorkspace workspace;
  @override
  ConsumerState<ChoresScreen> createState() => _ChoresScreenState();
}

class _ChoresScreenState extends ConsumerState<ChoresScreen> {
  Timer? _burstTimer;
  int _burstKey = 0;
  int? _gained;

  String get _id => widget.workspace.id;

  @override
  void dispose() {
    _burstTimer?.cancel();
    super.dispose();
  }

  ChoresController get _actions =>
      ref.read(choresControllerProvider(_id).notifier);

  void _burst(int points) {
    setState(() {
      _gained = points;
      _burstKey++;
    });
    _burstTimer?.cancel();
    _burstTimer = Timer(
      const Duration(milliseconds: 1600),
      () => mounted ? setState(() => _gained = null) : null,
    );
  }

  Future<void> _toggle(WorkspaceRecord chore) async {
    final outcome = await _actions.toggle(chore);
    if (mounted) _report(chore, outcome);
  }

  Future<void> _start(WorkspaceRecord chore) async {
    final ok = await _actions.toggleStarted(chore);
    if (!mounted) return;
    designToast(
      context,
      context.tr(
        ok
            ? (chore.status == WorkspaceStatus.inProgress
                  ? 'chores.back_to_do'
                  : 'chores.started')
            : 'workspaces.try_again',
        namedArgs: {'name': chore.title},
      ),
    );
  }

  void _report(WorkspaceRecord chore, ChoreDone outcome) {
    final args = {
      'name': chore.person,
      'points': '${chore.points}',
      'title': chore.title,
    };
    if (outcome == ChoreDone.earned) _burst(chore.points);
    if (outcome == ChoreDone.reopened) return;
    if (outcome == ChoreDone.pointsFailed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.tr('chores.points_failed', namedArgs: args)),
            action: SnackBarAction(
              label: context.tr('workspaces.try_again'),
              onPressed: () async {
                final retry = await _actions.award(chore);
                if (mounted) _report(chore, retry);
              },
            ),
          ),
        );
      return;
    }
    designToast(
      context,
      context.tr(switch (outcome) {
        ChoreDone.earned => 'chores.earned',
        ChoreDone.needsParent => 'chores.needs_parent',
        ChoreDone.needsAccount => 'chores.needs_account',
        ChoreDone.failed => 'workspaces.try_again',
        _ => 'chores.done_toast',
      }, namedArgs: outcome == ChoreDone.done ? {'name': chore.title} : args),
    );
  }

  @override
  Widget build(BuildContext c) {
    final state = ref.watch(choresControllerProvider(_id));
    final chores = ref.watch(choreItemsProvider(_id));
    final board = ref.watch(choresBoardProvider(_id));
    // Whose points the card shows: the first child who can earn.
    final star = board.value?.star;
    final starPoints = star == null
        ? 0
        : ref.watch(familyPointsProvider((_id, star.name)));
    final visible = chores.where(state.filter.matches).toList();
    final done = chores.where(ChoreFilter.done.matches).length;
    final total = chores.length;
    return Scaffold(
      backgroundColor: c.background,
      bottomNavigationBar: const WorkspaceNavigation(
        kind: WorkspaceKind.family,
        active: TmsRoute.workspacePlan,
        section: WorkspaceSection.chores,
      ),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KitHeader(
                  large: true,
                  // Opened from More rather than the tab bar.
                  back: TabsRouterScope.of(c) == null
                      ? c.tr('common.back')
                      : null,
                  title: c.tr('chores.title'),
                  subtitle: widget.workspace.name,
                  action: KitIconButton(
                    primary: true,
                    icon: TmsIcons.add,
                    tooltip: c.tr('chores.add'),
                    onPressed: () => showChoreAdd(c, _id),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    c.tr('chores.intro'),
                    style: TextStyle(fontSize: 13.5, color: c.muted),
                  ),
                ),
                const SizedBox(height: 14),
                TmsChipRow(
                  children: [
                    for (final f in ChoreFilter.values)
                      TmsChip(
                        label: c.tr('chores.filters.${f.name}'),
                        count: chores.where(f.matches).length,
                        selected: state.filter == f,
                        onTap: () => ref
                            .read(choresControllerProvider(_id).notifier)
                            .filter(f),
                      ),
                  ],
                ),
                if (!board.hasValue)
                  Expanded(
                    child: Center(
                      child: board.hasError
                          ? DesignButton(
                              c.tr('workspaces.try_again'),
                              onPressed: () =>
                                  ref.invalidate(choresBoardProvider(_id)),
                            )
                          : const CircularProgressIndicator(),
                    ),
                  )
                else
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                      children: [
                        DesignEntrance(
                          child: KitCard(
                            child: Row(
                              spacing: 14,
                              children: [
                                KitRing(
                                  size: 64,
                                  value: total == 0 ? 0 : done / total,
                                  label: '$done/$total',
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        total > 0 && done == total
                                            ? c.tr('chores.all_done')
                                            : c.plural(
                                                'chores.left',
                                                total - done,
                                              ),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (star != null) ...[
                                        const SizedBox(height: 2),
                                        Text.rich(
                                          TextSpan(
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: c.muted,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: c.tr(
                                                  'chores.points_line',
                                                  namedArgs: {
                                                    'name': star.name,
                                                  },
                                                ),
                                              ),
                                              TextSpan(
                                                text: c.tr(
                                                  'chores.points_value',
                                                  namedArgs: {
                                                    'points': '$starPoints',
                                                  },
                                                ),
                                                style: TextStyle(
                                                  color: c.lavender,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              TextSpan(
                                                text: c.tr(
                                                  'chores.points_tail',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                KitMiniButton(
                                  c.tr('chores.rewards'),
                                  onPressed: () =>
                                      WorkspaceSection.rewards.open(c),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (visible.isEmpty)
                          KitPop(
                            child: KitCard(
                              padding: const EdgeInsets.all(26),
                              child: Column(
                                children: [
                                  Text(
                                    c.tr('chores.empty_title'),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    c.tr('chores.empty_body'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        for (final (i, chore) in visible.indexed)
                          Padding(
                            key: ValueKey(chore.id),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: DesignEntrance(
                              order: i,
                              child: ChoreRow(
                                chore: chore,
                                photo: board.value?.people
                                    .where((p) => p.name == chore.person)
                                    .firstOrNull
                                    ?.photo,
                                onToggle: () => _toggle(chore),
                                onStart: () => _start(chore),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_gained != null)
            Positioned.fill(
              child: KitBurst(
                key: ValueKey(_burstKey),
                label: c.tr('chores.gained', namedArgs: {'points': '$_gained'}),
              ),
            ),
        ],
      ),
    );
  }
}
