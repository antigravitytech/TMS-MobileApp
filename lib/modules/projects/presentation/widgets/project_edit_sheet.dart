import '../../../../shared/widgets/tms_date_box.dart';
import 'project_people_fields.dart';
import 'project_ui.dart';

/// Name, outcome, dates, who can see it and colour. People and the level
/// of detail have their own places.
Future<void> showEditProject(BuildContext context, ProjectDetail project) =>
    showProjectSheet<void>(
      context,
      builder: (_) => _EditProject(context, project),
    );

class _EditProject extends ConsumerStatefulWidget {
  const _EditProject(this.page, this.project);
  final BuildContext page;
  final ProjectDetail project;

  @override
  ConsumerState<_EditProject> createState() => _EditProjectState();
}

class _EditProjectState extends ConsumerState<_EditProject> {
  late final _info = widget.project.info;
  late final _plan = widget.project.plan;
  late final _name = TextEditingController(text: _info.name);
  late final _outcome = TextEditingController(text: _plan.outcome);
  late DateTime _start = _info.start ?? _plan.start;
  late DateTime? _target = _info.target;
  late bool _confidential = _info.confidential;
  late String _color = _info.color;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _outcome.dispose();
    super.dispose();
  }

  bool get _badDates => _target?.isBefore(_start) ?? false;
  bool get _ready => _name.text.trim().length >= 2 && !_badDates;

  Future<void> _save() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final done = context.tr('project.saved');
    final outcome = _outcome.text.trim();
    try {
      await ref
          .read(projectDetailProvider(_info.id).notifier)
          .updateProject(
            ProjectChange(
              name: _name.text.trim(),
              description: outcome,
              start: _start,
              target: _target,
              confidential: _confidential,
              color: _color,
            ),
            outcome: outcome,
            start: _start,
          );
      if (!mounted) return;
      Navigator.pop(context);
      if (widget.page.mounted) designToast(widget.page, done);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = projectErrorText(context, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final moved = _start != (_info.start ?? _plan.start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Text(
          context.tr('project.edit.title'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        TmsTextField(
          label: context.tr('project.wz.name'),
          controller: _name,
          maxLength: 120,
          onChanged: (_) => setState(() {}),
        ),
        TmsTextField(
          label: context.tr('project.wz.outcome'),
          controller: _outcome,
          minLines: 3,
          maxLines: 6,
        ),
        TmsFormSection(
          label: context.tr('project.wz.start'),
          helper: moved && _start.isBefore(today())
              ? context.tr('project.new.past_start')
              : null,
          child: TmsDateBox(
            value: _start,
            empty: '',
            enabled: !_busy,
            onPicked: (day) => setState(() => _start = day),
          ),
        ),
        TmsFormSection(
          label: context.tr('project.edit.target'),
          child: TmsDateBox(
            value: _target,
            empty: context.tr('project.no_date'),
            enabled: !_busy,
            firstDate: _start,
            onPicked: (day) => setState(() => _target = day),
          ),
        ),
        if (_badDates)
          DesignLabel(
            context.tr('project.edit.bad_dates'),
            color: DesignColor.red,
          ),
        VisibilityField(
          confidential: _confidential,
          onChanged: (v) => setState(() => _confidential = v),
        ),
        TmsFormSection(
          label: context.tr('project.edit.color'),
          child: ColorPick(
            value: _color,
            onChanged: (c) => setState(() => _color = c),
          ),
        ),
        if (_error case final error?)
          Text(error, style: const TextStyle(color: DesignColor.red)),
        TmsButton(
          label: context.tr('project.save'),
          busy: _busy,
          onPressed: _ready ? _save : null,
        ),
      ],
    );
  }
}
