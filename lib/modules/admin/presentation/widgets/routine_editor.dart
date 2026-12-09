import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';
import 'admin_ui.dart';

part 'routine_questions.dart';

const _priorities = ['low', 'medium', 'high'];

Future<void> showRoutineEditor(BuildContext context, {Routine? routine}) =>
    designSheet<void>(
      context,
      title: context.tr(
        routine == null ? 'admin.routines.new' : 'admin.routines.edit',
      ),
      builder: (_) => _RoutineEditor(routine: routine),
    );

class _RoutineEditor extends ConsumerStatefulWidget {
  const _RoutineEditor({this.routine});
  final Routine? routine;
  @override
  ConsumerState<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends ConsumerState<_RoutineEditor> {
  late final Routine _start =
      widget.routine ??
      const Routine(
        title: '',
        fields: [RoutineField(label: '')],
      );
  late final _title = TextEditingController(text: _start.title);
  late final _description = TextEditingController(text: _start.description);
  late var _kind = _start.kind;
  late var _scope = _start.scope;
  late RoutineTarget? _team = _start.teamId == null
      ? null
      : (_start.teamId!, _start.teamName);
  late RoutineTarget? _person = _start.userId == null
      ? null
      : (_start.userId!, _start.userName);
  late var _frequency = _start.frequency;
  late var _weekday = _start.weekday ?? routineWeekdays.first;
  late var _due = _start.dueTime;
  late var _lateAllowed = _start.lateAllowed;
  late var _lateDays = _start.lateDays;
  late var _review = _start.managerReview;
  late var _attachments = _start.allowAttachments;
  late var _priority = _start.priority;
  late final _questions = [for (final f in _start.fields) _Question.from(f)];
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  void _update(VoidCallback change) => setState(change);

  Routine get _draft => Routine(
    id: _start.id,
    title: _title.text.trim(),
    kind: _kind,
    active: _start.active,
    scope: _scope,
    teamId: _team?.$1,
    teamName: _team?.$2 ?? '',
    userId: _person?.$1,
    userName: _person?.$2 ?? '',
    frequency: _frequency,
    weekday:
        _frequency == RoutineFrequency.weekly ||
            _frequency == RoutineFrequency.monthly
        ? _weekday
        : null,
    dueTime: _due,
    lateAllowed: _lateAllowed,
    lateDays: _lateDays,
    managerReview: _kind == RoutineKind.report && _review,
    allowAttachments: _attachments,
    priority: _priority,
    description: _description.text.trim(),
    memberCount: _start.memberCount,
    completionRate: _start.completionRate,
    fields: [
      if (_kind == RoutineKind.report)
        for (final q in _questions)
          if (q.label.text.trim().isNotEmpty) q.field,
    ],
  );

  Future<void> _pickDue() async {
    final parts = _due.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 17,
        minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
      ),
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _due = '${two(picked.hour)}:${two(picked.minute)}');
  }

  Future<void> _save() async {
    final draft = _draft;
    final error = routineError(draft);
    if (error != null) return setState(() => _error = context.tr(error));
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(routinesProvider.notifier).save(draft);
      if (!mounted) return;
      Navigator.pop(context);
      designToast(
        context,
        context.tr(
          draft.id.isEmpty ? 'admin.routines.created' : 'admin.routines.saved',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  Future<void> _delete() async {
    if (!await showTmsConfirmDialog(
      context,
      title: context.tr('admin.routines.delete'),
      message: context.tr(
        'admin.routines.delete_body',
        namedArgs: {'name': _start.title},
      ),
      confirmLabel: context.tr('admin.routines.delete'),
      icon: TmsIcons.delete,
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(routinesProvider.notifier).delete(_start);
      if (!mounted) return;
      Navigator.pop(context);
      designToast(context, context.tr('admin.routines.deleted'));
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = ref.watch(routineTargetsProvider).value;
    final report = _kind == RoutineKind.report;
    final weekly =
        _frequency == RoutineFrequency.weekly ||
        _frequency == RoutineFrequency.monthly;
    final scopes = [
      RoutineScope.all,
      if (targets == null || targets.teams.isNotEmpty) RoutineScope.team,
      RoutineScope.person,
    ];
    final pickable = switch (_scope) {
      RoutineScope.team => targets?.teams,
      RoutineScope.person => targets?.people,
      RoutineScope.all => null,
    };
    final picked = _scope == RoutineScope.team ? _team : _person;
    final dueParts = _due.split(':');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsFormSection(
          label: context.tr('admin.routines.kind_label'),
          helper: context.tr('admin.routines.kind.${_kind.name}_hint'),
          child: KitSegment<RoutineKind>(
            values: RoutineKind.values,
            selected: _kind,
            label: (k) => context.tr('admin.routines.kind.${k.name}'),
            onChanged: (k) => setState(() => _kind = k),
          ),
        ),
        TmsTextField(
          label: context.tr('admin.routines.title_label'),
          hint: context.tr('admin.routines.title_hint'),
          controller: _title,
        ),
        TmsFormSection(
          label: context.tr('admin.routines.who'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              DesignChoices(
                items: [
                  for (final s in scopes)
                    context.tr(switch (s) {
                      RoutineScope.all => 'admin.routines.everyone',
                      RoutineScope.team => 'admin.routines.team',
                      RoutineScope.person => 'admin.routines.person',
                    }),
                ],
                selected: scopes.indexOf(_scope).clamp(0, scopes.length - 1),
                onChanged: (i) => setState(() => _scope = scopes[i]),
              ),
              if (pickable != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in pickable)
                      TmsChip(
                        label: t.$2,
                        compact: true,
                        selected: picked?.$1 == t.$1,
                        onTap: () => setState(() {
                          if (_scope == RoutineScope.team) {
                            _team = t;
                          } else {
                            _person = t;
                          }
                        }),
                      ),
                  ],
                ),
            ],
          ),
        ),
        TmsFormSection(
          label: context.tr('admin.routines.frequency'),
          child: DesignChoices(
            items: [
              for (final f in RoutineFrequency.values)
                context.tr('admin.routines.freq.${f.name}'),
            ],
            selected: _frequency.index,
            onChanged: (i) =>
                setState(() => _frequency = RoutineFrequency.values[i]),
          ),
        ),
        if (weekly)
          TmsFormSection(
            label: context.tr('admin.routines.weekday'),
            child: TmsChipRow(
              padding: 0,
              children: [
                for (final (i, d) in routineWeekdays.indexed)
                  TmsChip(
                    label: DateFormat.E(
                      context.locale.toString(),
                    ).format(DateTime(2024, 1, 1 + i)),
                    selected: _weekday == d,
                    onTap: () => setState(() => _weekday = d),
                  ),
              ],
            ),
          ),
        TmsFormSection(
          label: context.tr('admin.routines.due'),
          child: TmsPickerBox(
            icon: TmsIcons.clock,
            text: DateFormat.jm(context.locale.toString()).format(
              DateTime(
                2024,
                1,
                1,
                int.tryParse(dueParts.first) ?? 0,
                int.tryParse(dueParts.elementAtOrNull(1) ?? '') ?? 0,
              ),
            ),
            onTap: _pickDue,
          ),
        ),
        _LateAndReview(editor: this),
        if (report)
          _Questions(questions: _questions, onChanged: () => setState(() {}))
        else ...[
          TmsFormSection(
            label: context.tr('admin.routines.priority'),
            child: DesignChoices(
              items: [for (final p in _priorities) context.tr('common.$p')],
              selected: _priorities.indexOf(_priority).clamp(0, 2),
              onChanged: (i) => setState(() => _priority = _priorities[i]),
            ),
          ),
          TmsTextField(
            label: context.tr('admin.routines.description'),
            controller: _description,
          ),
        ],
        if (_error != null)
          Text(_error!, style: const TextStyle(color: DesignColor.red)),
        TmsButton(
          label: context.tr('admin.routines.save'),
          busy: _busy,
          onPressed: _save,
        ),
        if (_start.id.isNotEmpty)
          TextButton.icon(
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: DesignColor.red),
            icon: const Icon(TmsIcons.delete, size: 18),
            label: Text(context.tr('admin.routines.delete')),
          ),
      ],
    );
  }
}
