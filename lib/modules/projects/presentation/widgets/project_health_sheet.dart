import '../../../../shared/widgets/tms_date_box.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../domain/project_health.dart';
import 'project_ui.dart';

/// The three parts of the health as `(name, level, reasons)`.
List<(String, HealthLevel, List<HealthReason>)> healthParts(PlanHealth h) => [
  ('schedule', h.schedule, h.scheduleReasons),
  ('cost', h.cost, h.costReasons),
  ('quality', h.quality, h.qualityReasons),
];

/// Why the health is what it is, what's missing, and a manager's own
/// judgement for a while.
Future<void> showHealthEvidence(BuildContext context, String projectId) =>
    showProjectSheet<void>(context, builder: (_) => _Evidence(projectId));

class _Evidence extends ConsumerWidget {
  const _Evidence(this.projectId);
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(projectDetailProvider(projectId)).value;
    if (p == null) return const SizedBox(height: 200);
    final h = p.health;
    final own = p.plan.override;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        Text(
          context.tr(
            'project.lens.title',
            namedArgs: {'h': healthName(context, h.overall).toLowerCase()},
          ),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: StateChip(
            healthName(context, h.overall),
            healthColor(context, h.overall),
          ),
        ),
        if (h.overridden && own != null)
          DesignLabel(
            context.tr(
              'project.lens.override',
              namedArgs: {
                'date': projectDay(context, own.expires),
                'h': healthName(context, h.computed),
                'reason': own.reason,
              },
            ),
          ),
        if (h.note case final note?) Text(reasonText(context, note)),
        for (final (name, level, reasons) in healthParts(h))
          ProjectCard(
            title: context.tr('project.dim.$name'),
            action: StateChip(
              levelName(context, level),
              levelColor(context, level),
            ),
            children: [
              if (reasons.isEmpty)
                DesignLabel(context.tr('project.lens.not_assessed')),
              for (final r in reasons) Text(reasonText(context, r)),
            ],
          ),
        if (h.missing.isNotEmpty)
          ProjectCard(
            title: context.tr('project.lens.missing'),
            children: [
              for (final r in h.missing) DesignLabel(reasonText(context, r)),
            ],
          ),
        DesignLabel(
          context.tr(
            'project.lens.rules',
            namedArgs: {'n': '${p.plan.reviewDays}'},
          ),
        ),
        if (p.can.manage) _OverrideForm(p),
      ],
    );
  }
}

class _OverrideForm extends ConsumerStatefulWidget {
  const _OverrideForm(this.project);
  final ProjectDetail project;

  @override
  ConsumerState<_OverrideForm> createState() => _OverrideFormState();
}

class _OverrideFormState extends ConsumerState<_OverrideForm> {
  var _status = 'amber';
  var _expires = addWorkingDays(today(), 5);
  final _reason = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save(void Function(PlanEditor e) change) async {
    if (_busy) return;
    setState(() => _busy = true);
    final saved = await saveProject(
      context,
      ref,
      widget.project.id,
      change,
      done: context.tr('project.saved'),
    );
    if (!mounted) return;
    if (saved) _reason.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ProjectCard(
    title: context.tr('project.lens.record_override'),
    spacing: DesignSpace.field,
    children: [
      DesignLabel(context.tr('project.lens.override_hint')),
      TmsDropdownField<String>(
        label: context.tr('project.health_title'),
        value: _status,
        options: const ['green', 'amber', 'red'],
        format: (s) => context.tr('project.health.$s'),
        onChanged: (s) => setState(() => _status = s),
      ),
      TmsFormSection(
        label: context.tr('project.lens.until'),
        child: TmsDateBox(
          value: _expires,
          empty: '',
          enabled: !_busy,
          firstDate: today(),
          onPicked: (day) => setState(() => _expires = day),
        ),
      ),
      TmsTextField(
        label: context.tr('project.f.reason'),
        controller: _reason,
        fillColor: context.background,
        onChanged: (_) => setState(() {}),
      ),
      DesignButton(
        context.tr('project.lens.save'),
        busy: _busy,
        onPressed: _reason.text.trim().isEmpty
            ? null
            : () => _save(
                (e) => e.overrideHealth(_status, _expires, _reason.text),
              ),
      ),
      if (widget.project.plan.override != null)
        DesignButton(
          context.tr('project.lens.remove'),
          secondary: true,
          onPressed: _busy ? null : () => _save((e) => e.removeOverride()),
        ),
    ],
  );
}
