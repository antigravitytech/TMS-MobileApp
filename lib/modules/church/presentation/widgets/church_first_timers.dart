import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../authentication/application/current_name.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart'
    show workspaceName;
import '../../application/church_controller.dart';
import 'church_first_timer_forms.dart';

/// The follow-up pipeline: New → Called → Visited → In class → Member.
/// The stage chips filter the list; a person opens their follow-up.
class ChurchFirstTimers extends ConsumerStatefulWidget {
  const ChurchFirstTimers({
    super.key,
    required this.view,
    required this.actions,
  });
  final ChurchView view;
  final ChurchController actions;
  @override
  ConsumerState<ChurchFirstTimers> createState() => _ChurchFirstTimersState();
}

class _ChurchFirstTimersState extends ConsumerState<ChurchFirstTimers> {
  int? _stage;

  @override
  Widget build(BuildContext c) {
    final view = widget.view;
    final me = ref.watch(currentNameProvider).first;
    final manage = ref.watch(churchCanManageProvider(view.space.id));
    final all = view.firstTimers;
    final list = [
      for (final f in all)
        if (_stage == null || f.stage == _stage) f,
    ];
    final members = all.where((f) => f.stage == 4).length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        Text(
          c.tr(
            'church.first_line',
            namedArgs: {
              'n': '${all.length}',
              'pct': all.isEmpty
                  ? '0'
                  : '${(members * 100 / all.length).round()}',
            },
          ),
          style: TextStyle(fontSize: 13.5, color: c.muted),
        ),
        const SizedBox(height: 12),
        TmsChipRow(
          padding: 0,
          children: [
            TmsChip(
              label: c.tr('church.live.all'),
              count: all.length,
              selected: _stage == null,
              onTap: () => setState(() => _stage = null),
            ),
            for (final (i, s) in firstTimerStages.indexed)
              TmsChip(
                label: c.tr('church.stages.$s'),
                count: all.where((f) => f.stage == i).length,
                color: firstTimerTone(c, i),
                dot: true,
                selected: _stage == i,
                onTap: () => setState(() => _stage = _stage == i ? null : i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (manage) ...[
          DesignButton(
            c.tr('church.add_first_timer'),
            secondary: true,
            onPressed: () => showFirstTimerSheet(
              c,
              widget.actions,
              units: [for (final u in view.units) u.title],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (all.isEmpty)
          const SpecialEmpty('firstTimers')
        else if (list.isEmpty)
          DesignLabel(c.tr('church.live.stage_empty'), centered: true)
        else
          KitList(
            children: [
              for (final f in list)
                InkWell(
                  key: ValueKey(f.id),
                  onTap: () => showFirstTimerDetails(
                    c,
                    workspaceId: view.space.id,
                    churchName: workspaceName(c, view.space),
                    record: f,
                    actions: widget.actions,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      spacing: 12,
                      children: [
                        DesignAvatar(
                          kitPerson(f.title).$1,
                          size: 36,
                          color: firstTimerTone(c, f.stage),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                c.tr(
                                  'church.first_came',
                                  namedArgs: {
                                    'when': specialWhen(c, f.date, view.today),
                                    'who': (f.fields['followsUp'] ?? '').isEmpty
                                        ? c.tr('church.nobody')
                                        : f.fields['followsUp']!,
                                  },
                                ),
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: 6,
                          children: [
                            KitStatus(
                              c.tr(
                                'church.stages.${firstTimerStages[f.stage.clamp(0, 4)]}',
                              ),
                              firstTimerTone(c, f.stage),
                            ),
                            if (manage && f.stage < 4)
                              _NextStage(
                                record: f,
                                me: me,
                                actions: widget.actions,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// "Call →", "Visit →"…: moves the person on to the next stage.
class _NextStage extends StatelessWidget {
  const _NextStage({
    required this.record,
    required this.me,
    required this.actions,
  });
  final WorkspaceRecord record;
  final String me;
  final ChurchController actions;

  @override
  Widget build(BuildContext c) {
    final f = record;
    final stage = f.stage;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          final next = c.tr('church.stages.${firstTimerStages[stage + 1]}');
          final ok = await actions.advance(f, me);
          if (!c.mounted) return;
          specialToast(c, ok, 'church.moved', {'name': f.title, 'stage': next});
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            '${c.tr('church.next.${firstTimerStages[stage]}')} →',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.lavender,
            ),
          ),
        ),
      ),
    );
  }
}
