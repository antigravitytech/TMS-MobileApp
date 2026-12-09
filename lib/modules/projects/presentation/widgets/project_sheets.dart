import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/media_service.dart';
import '../../../../shared/design/attachment_source_sheet.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/project_detail_controller.dart';
import '../../domain/project_plan.dart';
import '../project_detail_screen.dart';

part 'project_forms.dart';

Future<void> showDeliverableSheet(
  BuildContext context,
  String projectId,
  String deliverableId,
) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _DeliverableSheet(projectId, deliverableId),
);

class _DeliverableSheet extends ConsumerStatefulWidget {
  const _DeliverableSheet(this.projectId, this.id);
  final String projectId, id;
  @override
  ConsumerState<_DeliverableSheet> createState() => _DeliverableSheetState();
}

class _DeliverableSheetState extends ConsumerState<_DeliverableSheet> {
  var _busy = false;

  ProjectDetailController get _plan =>
      ref.read(projectDetailProvider(widget.projectId).notifier);

  Future<void> _run(Future<void> Function() action, String toast) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) designToast(context, toast);
    } catch (error) {
      if (mounted) projectError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addEvidence(Deliverable d) async {
    final source = await chooseAttachmentSource(
      context,
      title: context.tr('project.sheet.add_evidence'),
    );
    if (source == null || !mounted) return;
    final files = await MediaService.pickLocalAttachments(source);
    if (files.isEmpty || !mounted) return;
    final toast = context.tr('project.sheet.evidence_added');
    await _run(() async {
      for (final f in files) {
        final latest = ref
            .read(projectDetailProvider(widget.projectId))
            .value!
            .deliverables
            .firstWhere((x) => x.id == d.id);
        await _plan.addEvidence(latest, f.name);
      }
    }, toast);
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(projectDetailProvider(widget.projectId)).value;
    final d = p?.deliverables.where((d) => d.id == widget.id).firstOrNull;
    if (p == null || d == null) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final tasks = p.tasksOf(d).toList();
    final done = tasks.where((t) => t.state == PlanTaskState.done).length;
    final review = d.state == DeliverableState.submitted && d.reviewer == p.me;
    final submit = !p.closed && d.state.submittable && d.owner == p.me;
    final facts = [
      (TmsIcons.person, 'owner', p.nameOf(d.owner)),
      (TmsIcons.verified, 'reviewer', p.nameOf(d.reviewer)),
      if (d.due case final due?)
        (TmsIcons.calendar, 'due', projectDay(context, due)),
      (
        TmsIcons.checkSquare,
        'tasks',
        context.tr(
          'project.sheet.tasks_done',
          namedArgs: {'done': '$done', 'total': '${tasks.length}'},
        ),
      ),
      if (d.accept.isNotEmpty) (TmsIcons.shieldTick, 'accept_when', d.accept),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(
                    d.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TmsChip(
                    label: context.tr('project.del.${d.state.code}'),
                    color: deliverableColor(d.state),
                    dot: true,
                    compact: true,
                  ),
                ],
              ),
            ),
            DesignLabel(
              context.tr(
                'project.sheet.version',
                namedArgs: {'n': '${d.version}'},
              ),
            ),
          ],
        ),
        if (d.state == DeliverableState.returned && d.returnReason.isNotEmpty)
          DesignLabel(
            context.tr(
              'project.sheet.last_return',
              namedArgs: {'reason': d.returnReason},
            ),
            color: DesignColor.red,
          ),
        DesignSection(
          children: [
            for (final (icon, key, value) in facts)
              DesignTile(
                icon: icon,
                title: value,
                subtitle: context.tr('project.sheet.$key'),
              ),
          ],
        ),
        TmsFormSection(
          label: context.tr('project.sheet.evidence'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              if (d.evidence.isEmpty)
                DesignLabel(context.tr('project.sheet.no_evidence'))
              else
                for (final e in d.evidence)
                  Row(
                    spacing: 8,
                    children: [
                      Icon(TmsIcons.attachment, size: 16, color: context.muted),
                      Expanded(child: Text(e.text)),
                    ],
                  ),
              if (!p.closed && d.owner == p.me && d.state.submittable)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _busy ? null : () => _addEvidence(d),
                    icon: const Icon(TmsIcons.add, size: 18),
                    label: Text(context.tr('project.sheet.add_evidence')),
                  ),
                ),
            ],
          ),
        ),
        if (review)
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: DesignButton(
                  context.tr(
                    'project.sheet.accept',
                    namedArgs: {'n': '${d.version}'},
                  ),
                  busy: _busy,
                  onPressed: () => _run(
                    () => _plan.accept(d),
                    context.tr(
                      'project.sheet.accepted',
                      namedArgs: {'name': d.name},
                    ),
                  ),
                ),
              ),
              Expanded(
                child: DesignButton(
                  context.tr('project.sheet.return'),
                  secondary: true,
                  onPressed: _busy ? null : () => _showReturn(context, p, d),
                ),
              ),
            ],
          )
        else if (submit)
          DesignButton(
            context.tr(
              d.state == DeliverableState.returned
                  ? 'project.resubmit'
                  : 'project.submit_for_review',
            ),
            icon: TmsIcons.send,
            busy: _busy,
            onPressed: () => _run(
              () => _plan.submit(d),
              context.tr(
                'project.sheet.submitted',
                namedArgs: {'name': p.nameOf(d.reviewer)},
              ),
            ),
          ),
        TmsFormSection(
          label: context.tr('project.sheet.history'),
          child: d.history.isEmpty
              ? DesignLabel(context.tr('project.sheet.no_history'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    for (final h in d.history.reversed)
                      DesignLabel('${projectDay(context, h.at)} · ${h.text}'),
                  ],
                ),
        ),
      ],
    );
  }
}
