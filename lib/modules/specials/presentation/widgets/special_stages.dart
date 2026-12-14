import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/special_actions.dart';
import 'special_compose.dart';
import 'special_records.dart';

/// A record's stage index, from its `stage` field.
extension SpecialStage on WorkspaceRecord {
  int get stage =>
      int.tryParse(fields['stage'] ?? '') ??
      switch (status) {
        WorkspaceStatus.inProgress => 1,
        WorkspaceStatus.done => 2,
        _ => 0,
      };
}

/// Items that move through stages (e.g. Reported → Being fixed → Fixed):
/// filter chips, a tick for the last stage, a pill that advances the stage
/// and an add box. Estate issues and Committee action items use it.
class SpecialStageList extends ConsumerStatefulWidget {
  const SpecialStageList({
    super.key,
    required this.workspace,
    required this.section,
    required this.records,
    required this.stages,
    required this.copy,
    this.onAdd,
    this.addLabelKey = 'specials.add',
    this.reopenLabelKey = 'workspaces.reopen',
    this.onStage,
    this.recordActions,
    this.personKey,
    this.busy = false,
  });
  final LocalWorkspace workspace;
  final WorkspaceSection section;
  final List<WorkspaceRecord> records;

  /// Stage codes in order; the last one means done.
  final List<String> stages;

  /// Copy prefix holding `intro`, `hint`, `added_by` and `stages.<code>`.
  final String copy;
  final VoidCallback? onAdd;
  final String addLabelKey, reopenLabelKey;
  final void Function(WorkspaceRecord, int)? onStage;
  final Widget Function(WorkspaceRecord)? recordActions;

  /// Copy key taking `name` for the person line, such as "Assigned to:
  /// {name}". With it the date reads "Due {date}", as on the web.
  final String? personKey;
  final bool busy;
  @override
  ConsumerState<SpecialStageList> createState() => _SpecialStageListState();
}

class _SpecialStageListState extends ConsumerState<SpecialStageList> {
  int? filter;
  final _draft = TextEditingController();

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _report() async {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    final by = context.tr('${widget.copy}.added_by');
    final done = context.tr('specials.item_added', namedArgs: {'title': text});
    final ok = await ref
        .read(specialActionsProvider(widget.workspace.id))
        .addStaged(widget.section, text, by);
    if (!mounted) return;
    if (ok) _draft.clear();
    designToast(context, ok ? done : context.tr('workspaces.try_again'));
  }

  /// Who it's with and when it's due, as the row's second line.
  String _meta(BuildContext c, WorkspaceRecord x, DateFormat date) {
    final key = widget.personKey;
    return [
      if (x.person.isNotEmpty)
        key == null ? x.person : c.tr(key, namedArgs: {'name': x.person}),
      if (x.date case final due?)
        key == null
            ? date.format(due)
            : c.tr('specials.due_on', namedArgs: {'date': date.format(due)}),
    ].join(' · ');
  }

  /// Still open and past its date.
  bool _late(WorkspaceRecord x, int last) {
    final due = x.date;
    return due != null &&
        x.stage < last &&
        due.isBefore(DateUtils.dateOnly(DateTime.now()));
  }

  @override
  Widget build(BuildContext c) {
    final issues = widget.records;
    final last = widget.stages.length - 1;
    final actions = widget.onStage == null
        ? ref.read(specialActionsProvider(widget.workspace.id))
        : null;
    final date = DateFormat.yMMMd(c.locale.toString());
    final tones = [c.muted, KitColor.progress, KitColor.done];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        specialIntro(c, '${widget.copy}.intro'),
        // One row that scrolls sideways, as the tab chips do.
        TmsChipRow(
          padding: 0,
          children: [
            TmsChip(
              label: c.tr('common.all'),
              count: issues.length,
              selected: filter == null,
              onTap: () => setState(() => filter = null),
            ),
            for (final (i, s) in widget.stages.indexed)
              TmsChip(
                label: c.tr('${widget.copy}.stages.$s'),
                count: issues.where((x) => x.stage == i).length,
                selected: filter == i,
                onTap: () => setState(() => filter = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (issues.isEmpty) SpecialEmpty(widget.section.name),
        for (final (i, x)
            in issues.where((x) => filter == null || x.stage == filter).indexed)
          Padding(
            key: ValueKey(x.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: DesignEntrance(
              order: i,
              child: Opacity(
                opacity: x.stage == last ? .6 : 1,
                child: KitCard(
                  padding: const EdgeInsets.fromLTRB(10, 14, 8, 14),
                  child: Row(
                    spacing: 8,
                    children: [
                      KitTick(
                        size: 24,
                        tapTarget: 36,
                        on: x.stage == last,
                        label: c.tr(
                          x.stage == last && widget.onStage != null
                              ? widget.reopenLabelKey
                              : 'specials.mark_done',
                        ),
                        onTap: widget.busy
                            ? null
                            : () async {
                                final next = x.stage == last ? 0 : last;
                                if (widget.onStage case final change?) {
                                  change(x, next);
                                  return;
                                }
                                final done = c.tr(
                                  'specials.done_toast',
                                  namedArgs: {'title': x.title},
                                );
                                final fixing = x.stage != last;
                                final ok = await actions!.setStage(
                                  x,
                                  fixing ? last : 0,
                                  last: last,
                                );
                                if (ok && fixing && c.mounted) {
                                  designToast(c, done);
                                }
                              },
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: x.stage == last
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationColor: KitColor.tick,
                              ),
                            ),
                            if (widget.onStage != null &&
                                (x.person.isNotEmpty || x.date != null))
                              Text(
                                _meta(c, x, date),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _late(x, last)
                                      ? DesignColor.red
                                      : c.muted,
                                ),
                              ),
                            if (x.notes.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  x.notes,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.busy
                            ? null
                            : () {
                                final next =
                                    (x.stage + 1) % widget.stages.length;
                                if (widget.onStage case final change?) {
                                  change(x, next);
                                } else {
                                  actions!.setStage(x, next, last: last);
                                }
                              },
                        child: KitPop(
                          key: ValueKey(x.stage),
                          child: KitStatus(
                            c.tr(
                              '${widget.copy}.stages.${widget.stages[x.stage.clamp(0, last)]}',
                            ),
                            tones[x.stage
                                .clamp(0, last)
                                .clamp(0, tones.length - 1)],
                          ),
                        ),
                      ),
                      if (widget.recordActions case final buildActions?)
                        buildActions(x),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: DesignSpace.item),
        if (widget.onAdd != null)
          DesignButton(
            c.tr(widget.addLabelKey),
            secondary: true,
            onPressed: widget.busy ? null : widget.onAdd,
          )
        else
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: KitInput(
                  controller: _draft,
                  hint: c.tr('${widget.copy}.hint'),
                ),
              ),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _report,
                  style: FilledButton.styleFrom(
                    backgroundColor: DesignColor.purple,
                    foregroundColor: DesignColor.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(c.tr('specials.add')),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
