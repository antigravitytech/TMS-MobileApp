part of 'project_sheets.dart';

/// A sheet with one or two text fields and a main button. [save] gets the
/// field values and returns a validation key, or null once it has saved.
class _TextForm extends StatefulWidget {
  const _TextForm({
    required this.fields,
    required this.button,
    required this.save,
    this.intro,
    this.extra,
  });

  /// `(label, hint)` for each field.
  final List<(String, String)> fields;
  final String button;
  final String? intro;
  final Widget? extra;
  final Future<String?> Function(List<String> values) save;

  @override
  State<_TextForm> createState() => _TextFormState();
}

class _TextFormState extends State<_TextForm> {
  late final _controllers = [
    for (final _ in widget.fields) TextEditingController(),
  ];
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    String? error;
    try {
      error = await widget.save([for (final c in _controllers) c.text]);
    } catch (e) {
      // A toast would sit behind the sheet, so the error shows on the form.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = projectErrorText(context, e);
        });
      }
      return;
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = context.tr(error!);
      });
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      if (widget.intro != null) DesignLabel(widget.intro!),
      for (final (i, (label, hint)) in widget.fields.indexed)
        TmsTextField(
          label: label,
          hint: hint,
          controller: _controllers[i],
          autofocus: i == 0,
          errorText: i == 0 ? _error : null,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
      ?widget.extra,
      TmsButton(label: widget.button, busy: _busy, onPressed: _submit),
    ],
  );
}

/// Asks what needs to change and returns [d]. True once it was returned.
Future<bool> _showReturn(
  BuildContext context,
  ProjectDetail p,
  Deliverable d,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  var returned = false;
  await designSheet<void>(
    context,
    title: context.tr(
      'project.sheet.return_title',
      namedArgs: {'name': d.name},
    ),
    builder: (sheet) => _TextForm(
      fields: [
        (
          context.tr('project.sheet.return_reason'),
          context.tr('project.sheet.return_hint'),
        ),
      ],
      button: context.tr('project.sheet.return'),
      save: (v) async {
        final error = projectChangeError(reason: v.first);
        if (error != null) return error;
        await container
            .read(projectDetailProvider(p.id).notifier)
            .returnFor(d, v.first);
        returned = true;
        return null;
      },
    ),
  );
  return returned;
}

Future<void> showAddDeliverableSheet(BuildContext context, ProjectDetail p) {
  final container = ProviderScope.containerOf(context, listen: false);
  final toast = context.tr('project.add_deliverable.added');
  var owner = p.people.containsKey(p.me) ? p.me : p.people.keys.first;
  return designSheet<void>(
    context,
    title: context.tr('project.add_deliverable.title'),
    builder: (sheet) => _TextForm(
      intro: context.tr('project.first_deliverable_body'),
      fields: [
        (
          context.tr('project.add_deliverable.name'),
          context.tr('project.add_deliverable.name_hint'),
        ),
        (
          context.tr('project.add_deliverable.accept'),
          context.tr('project.add_deliverable.accept_hint'),
        ),
      ],
      extra: StatefulBuilder(
        builder: (context, update) => TmsFormSection(
          label: context.tr('project.add_deliverable.owner'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(key: id, value: name) in p.people.entries)
                TmsChip(
                  label: id == p.me ? context.tr('project.you') : name,
                  compact: true,
                  selected: owner == id,
                  onTap: () => update(() => owner = id),
                ),
            ],
          ),
        ),
      ),
      button: context.tr('project.add_deliverable.title'),
      save: (v) async {
        final error = projectChangeError(name: v.first);
        if (error != null) return error;
        await container
            .read(projectDetailProvider(p.id).notifier)
            .addDeliverable(name: v.first, owner: owner, accept: v.last);
        if (sheet.mounted) designToast(sheet, toast);
        return null;
      },
    ),
  );
}

Future<void> showCloseProjectSheet(BuildContext context, ProjectDetail p) {
  final container = ProviderScope.containerOf(context, listen: false);
  final plan = container.read(projectDetailProvider(p.id).notifier);
  final open = p.deliverables
      .where(
        (d) =>
            d.state != DeliverableState.accepted &&
            d.state != DeliverableState.cancelled,
      )
      .length;
  if (p.closed) {
    final toast = context.tr('project.close.reopened');
    return designSheet<void>(
      context,
      title: context.tr('project.close.reopen'),
      builder: (sheet) => _TextForm(
        fields: [
          (
            context.tr('project.close.why_reopen'),
            context.tr('project.close.why_reopen_hint'),
          ),
        ],
        button: context.tr('project.close.reopen'),
        save: (v) async {
          final error = projectChangeError(reason: v.first);
          if (error != null) return error;
          await plan.reopen(v.first);
          if (sheet.mounted) designToast(sheet, toast);
          return null;
        },
      ),
    );
  }
  final toast = context.tr('project.close.closed');
  return designSheet<void>(
    context,
    title: context.tr('project.close.title'),
    builder: (sheet) => _TextForm(
      intro: [
        context.plural('project.close.open_items', open),
        if (open > 0) context.tr('project.close.open_body'),
      ].join(' '),
      fields: [
        (
          context.tr('project.close.lesson'),
          context.tr('project.close.lesson_hint'),
        ),
      ],
      button: context.tr('project.close.title'),
      save: (v) async {
        final error = projectChangeError(lesson: v.first);
        if (error != null) return error;
        await plan.close(v.first);
        if (sheet.mounted) designToast(sheet, toast);
        return null;
      },
    ),
  );
}

/// "+ Milestone": a name and a date, by default a week from today.
Future<void> showAddMilestoneSheet(BuildContext context, ProjectDetail p) {
  final container = ProviderScope.containerOf(context, listen: false);
  final toast = context.tr('project.add_milestone.added');
  final today = DateUtils.dateOnly(DateTime.now());
  var date = today.add(const Duration(days: 7));
  return designSheet<void>(
    context,
    title: context.tr('project.add_milestone.title'),
    builder: (sheet) => _TextForm(
      fields: [
        (
          context.tr('project.add_milestone.name'),
          context.tr('project.add_milestone.name_hint'),
        ),
      ],
      extra: StatefulBuilder(
        builder: (context, update) => TmsFormSection(
          label: context.tr('project.add_milestone.date'),
          child: TmsPickerBox(
            icon: TmsIcons.calendar,
            text: MaterialLocalizations.of(context).formatMediumDate(date),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(today.year - 1),
                lastDate: DateTime(today.year + 5),
              );
              if (picked != null) update(() => date = picked);
            },
          ),
        ),
      ),
      button: context.tr('project.add_milestone.title'),
      save: (v) async {
        final error = projectChangeError(name: v.first);
        if (error != null) return error;
        await container
            .read(projectDetailProvider(p.id).notifier)
            .addMilestone(title: v.first, date: date);
        if (sheet.mounted) designToast(sheet, toast);
        return null;
      },
    ),
  );
}
