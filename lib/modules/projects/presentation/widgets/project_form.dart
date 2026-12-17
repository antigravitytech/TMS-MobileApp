import '../../../../shared/widgets/tms_date_box.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import 'project_ui.dart';

export 'saved_field.dart';

enum _Kind { text, lines, number, date, choice, check, checks }

/// One field of a [showProjectForm] sheet. Its value is read by [name].
class FormFieldSpec {
  const FormFieldSpec.text(
    this.name,
    this.label, {
    this.hint,
    this.required = false,
    this.initial = '',
  }) : _kind = _Kind.text,
       min = null,
       options = const [];

  const FormFieldSpec.lines(
    this.name,
    this.label, {
    this.hint,
    this.required = false,
    this.initial = '',
  }) : _kind = _Kind.lines,
       min = null,
       options = const [];

  /// A number no lower than [min].
  const FormFieldSpec.number(
    this.name,
    this.label, {
    this.hint,
    this.required = false,
    this.initial = '',
    this.min,
  }) : _kind = _Kind.number,
       options = const [];

  const FormFieldSpec.date(this.name, this.label, DateTime this.initial)
    : _kind = _Kind.date,
      hint = null,
      required = true,
      min = null,
      options = const [];

  /// One of [options], as `(value, label)`.
  const FormFieldSpec.choice(
    this.name,
    this.label,
    this.options,
    String this.initial,
  ) : _kind = _Kind.choice,
      hint = null,
      required = true,
      min = null;

  const FormFieldSpec.check(this.name, this.label)
    : _kind = _Kind.check,
      hint = null,
      required = false,
      min = null,
      initial = false,
      options = const [];

  /// Any of [options], as `(value, label)`.
  const FormFieldSpec.checks(this.name, this.label, this.options)
    : _kind = _Kind.checks,
      hint = null,
      required = false,
      min = null,
      initial = const <String>[];

  final String name, label;
  final String? hint;
  final bool required;
  final num? min;
  final Object initial;
  final List<(String, String)> options;
  final _Kind _kind;
}

/// What was entered, by field name.
extension type FormEntries(Map<String, Object> _values) {
  String text(String name) => '${_values[name] ?? ''}'.trim();
  double? number(String name) =>
      double.tryParse(text(name).replaceAll(',', ''));
  DateTime date(String name) => _values[name]! as DateTime;
  bool check(String name) => _values[name] == true;
  List<String> checks(String name) =>
      (_values[name] as List<Object?>? ?? const []).cast<String>();
}

/// A short form for a change to the plan. [save] returns what's wrong, or
/// null once it has saved; a failure is shown on the form, which keeps what
/// was typed. True when it was saved.
Future<bool> showProjectForm(
  BuildContext context, {
  required String title,
  String? hint,
  required List<FormFieldSpec> fields,
  required String button,
  required Future<String?> Function(FormEntries values) save,
}) async =>
    await designSheet<bool>(
      context,
      title: title,
      builder: (_) =>
          _ProjectForm(hint: hint, fields: fields, button: button, save: save),
    ) ??
    false;

class _ProjectForm extends StatefulWidget {
  const _ProjectForm({
    required this.hint,
    required this.fields,
    required this.button,
    required this.save,
  });
  final String? hint;
  final List<FormFieldSpec> fields;
  final String button;
  final Future<String?> Function(FormEntries values) save;

  @override
  State<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<_ProjectForm> {
  late final _values = <String, Object>{
    for (final f in widget.fields) f.name: f.initial,
  };
  FormEntries get _entries => FormEntries(_values);
  String? _error;
  var _busy = false;

  void _set(String name, Object value) => setState(() {
    _values[name] = value;
    _error = null;
  });

  bool _tooLow(FormFieldSpec f) =>
      f._kind == _Kind.number &&
      _entries.text(f.name).isNotEmpty &&
      switch (_entries.number(f.name)) {
        null => true,
        final n => f.min != null && n < f.min!,
      };

  bool get _ready => widget.fields.every(
    (f) => !(f.required && _entries.text(f.name).isEmpty) && !_tooLow(f),
  );

  Future<void> _submit() async {
    if (!_ready || _busy) return;
    setState(() => _busy = true);
    String? error;
    try {
      error = await widget.save(_entries);
    } on Object catch (e) {
      error = mounted ? projectErrorText(context, e) : '';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Widget _field(FormFieldSpec f, {required bool first}) => switch (f._kind) {
    _Kind.date => TmsFormSection(
      label: f.label,
      child: TmsDateBox(
        value: _entries.date(f.name),
        empty: '',
        enabled: !_busy,
        onPicked: (day) => _set(f.name, day),
      ),
    ),
    _Kind.choice => TmsDropdownField<String>(
      label: f.label,
      value: _entries.text(f.name),
      options: [for (final (value, _) in f.options) value],
      format: (value) =>
          f.options.where((o) => o.$1 == value).firstOrNull?.$2 ?? value,
      onChanged: (value) => _set(f.name, value),
    ),
    _Kind.check => CheckboxListTile(
      value: _entries.check(f.name),
      onChanged: (on) => _set(f.name, on ?? false),
      title: Text(f.label, style: const TextStyle(fontSize: 14.5)),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
    ),
    _Kind.checks => TmsFormSection(
      label: f.label,
      child: DesignSection(
        children: [
          for (final (value, label) in f.options)
            CheckboxListTile(
              value: _entries.checks(f.name).contains(value),
              onChanged: (on) => _set(f.name, [
                for (final v in _entries.checks(f.name))
                  if (v != value) v,
                if (on ?? false) value,
              ]),
              title: Text(label, style: const TextStyle(fontSize: 14.5)),
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ],
      ),
    ),
    _ => TmsTextField(
      label: f.label,
      hint: f.hint,
      initialValue: '${f.initial}',
      autofocus: first,
      enabled: !_busy,
      minLines: f._kind == _Kind.lines ? 3 : null,
      maxLines: f._kind == _Kind.lines ? 6 : 1,
      keyboardType: switch (f._kind) {
        _Kind.number => const TextInputType.numberWithOptions(decimal: true),
        _Kind.lines => TextInputType.multiline,
        _ => null,
      },
      errorText: _tooLow(f)
          ? context.tr(
              'project.f.at_least',
              namedArgs: {'min': '${f.min ?? 0}'},
            )
          : null,
      onChanged: (v) => _set(f.name, v),
      onSubmitted: f._kind == _Kind.lines ? null : (_) => _submit(),
    ),
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      if (widget.hint case final hint?) DesignLabel(hint),
      for (final (i, f) in widget.fields.indexed) _field(f, first: i == 0),
      if (_error case final error? when error.isNotEmpty)
        Text(error, style: const TextStyle(color: DesignColor.red)),
      TmsButton(
        label: widget.button,
        busy: _busy,
        onPressed: _ready ? _submit : null,
      ),
    ],
  );
}

/// A [showProjectForm] that saves a change to the plan and then says [done],
/// with Undo when [undo]. [check] says what's wrong before anything is sent.
Future<bool> showPlanForm(
  BuildContext context,
  WidgetRef ref,
  String projectId, {
  required String title,
  String? hint,
  required List<FormFieldSpec> fields,
  required String button,
  required void Function(PlanEditor edit, FormEntries values) change,
  String? Function(FormEntries values)? check,
  String Function(FormEntries values)? done,
  bool undo = false,
}) async {
  UndoPlan? back;
  var text = context.tr('project.saved');
  final saved = await showProjectForm(
    context,
    title: title,
    hint: hint,
    fields: fields,
    button: button,
    save: (values) async {
      final wrong = check?.call(values);
      if (wrong != null) return wrong;
      back = await ref
          .read(projectDetailProvider(projectId).notifier)
          .edit((e) => change(e, values));
      if (done != null) text = done(values);
      return null;
    },
  );
  if (saved && context.mounted) {
    projectSaved(context, text, undo ? back : null);
  }
  return saved;
}
