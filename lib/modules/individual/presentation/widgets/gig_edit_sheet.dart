import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/gigs_controller.dart';

/// The gig's details: name, description, health and milestones. Returns
/// the edit to save, or null when dismissed.
Future<GigEdit?> showGigEditSheet(BuildContext context, WorkspaceRecord gig) =>
    designSheet<GigEdit>(
      context,
      title: context.tr('individual.gig.details'),
      builder: (_) => _GigEditForm(gig: gig),
    );

/// Toast copy for a gig save.
String gigOutcomeText(BuildContext context, GigOutcome outcome) =>
    context.tr(switch (outcome) {
      GigOutcome.saved => 'individual.gig.saved',
      GigOutcome.partial => 'individual.gig.partial',
      GigOutcome.planMissing => 'individual.new_gig.plan_missing',
      GigOutcome.invalid => 'individual.gig.invalid',
      GigOutcome.fromTasks => 'individual.milestone_from_tasks',
      GigOutcome.failed => 'workspaces.try_again',
    });

class _Row {
  _Row(this.id, String name, this.due)
    : name = TextEditingController(text: name);
  final String? id;
  final TextEditingController name;
  DateTime? due;
}

class _GigEditForm extends StatefulWidget {
  const _GigEditForm({required this.gig});
  final WorkspaceRecord gig;
  @override
  State<_GigEditForm> createState() => _GigEditFormState();
}

class _GigEditFormState extends State<_GigEditForm> {
  late final _name = TextEditingController(text: widget.gig.title);
  late final _description = TextEditingController(text: widget.gig.notes);
  late bool _atRisk = widget.gig.atRisk;
  late final _rows = [
    for (final m in [
      ...gigMilestones(widget.gig),
      ...missingMilestones(widget.gig),
    ])
      _Row(m.id, m.name, m.due),
  ];

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    for (final r in _rows) {
      r.name.dispose();
    }
    super.dispose();
  }

  void _save() => Navigator.pop<GigEdit>(context, (
    name: _name.text,
    description: _description.text,
    atRisk: _atRisk,
    milestones: [
      for (final r in _rows) (id: r.id, name: r.name.text, due: r.due),
    ],
  ));

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignField(
          label: context.tr('individual.gig.name'),
          controller: _name,
        ),
        DesignField(
          label: context.tr('individual.gig.description'),
          controller: _description,
          lines: 3,
        ),
        DesignChoices(
          items: [
            context.tr('individual.on_track'),
            context.tr('individual.at_risk'),
          ],
          selected: _atRisk ? 1 : 0,
          onChanged: (i) => setState(() => _atRisk = i == 1),
        ),
        DesignLabel(context.tr('individual.gig.milestones')),
        for (final (i, row) in _rows.indexed)
          Row(
            key: ObjectKey(row),
            spacing: 6,
            children: [
              Expanded(
                child: DesignField(
                  label: context.tr(
                    'individual.gig.milestone_n',
                    namedArgs: {'n': '${i + 1}'},
                  ),
                  controller: row.name,
                ),
              ),
              TextButton.icon(
                icon: const Icon(TmsIcons.calendar, size: 16),
                label: Text(
                  row.due == null
                      ? context.tr('individual.gig.no_date')
                      : date.formatShortMonthDay(row.due!),
                ),
                onPressed: () async {
                  final picked = await pickWorkspaceDate(context, row.due);
                  if (picked != null && mounted) {
                    setState(() => row.due = picked);
                  }
                },
              ),
              IconButton(
                tooltip: context.tr('individual.gig.remove_milestone'),
                icon: const Icon(TmsIcons.delete, size: 18),
                onPressed: () => setState(() => _rows.remove(row)),
              ),
            ],
          ),
        DesignButton(
          context.tr('individual.gig.add_milestone'),
          icon: TmsIcons.add,
          secondary: true,
          onPressed: () => setState(() => _rows.add(_Row(null, '', null))),
        ),
        DesignButton(context.tr('individual.gig.save'), onPressed: _save),
      ],
    );
  }
}
