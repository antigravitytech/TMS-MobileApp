part of 'routine_editor.dart';

/// One question being edited.
class _Question {
  _Question.from(RoutineField f)
    : id = f.id,
      label = TextEditingController(text: f.label),
      options = TextEditingController(text: f.options.join(', ')),
      type = f.type,
      required = f.required;

  final String? id;
  final TextEditingController label, options;
  RoutineFieldType type;
  bool required;

  RoutineField get field => RoutineField(
    id: id,
    label: label.text.trim(),
    type: type,
    required: required,
    options: type == RoutineFieldType.choice
        ? [
            for (final o in options.text.split(','))
              if (o.trim().isNotEmpty) o.trim(),
          ]
        : const [],
  );

  void dispose() {
    label.dispose();
    options.dispose();
  }
}

/// Late logs, review and attachments.
class _LateAndReview extends StatelessWidget {
  const _LateAndReview({required this.editor});
  final _RoutineEditorState editor;
  @override
  Widget build(BuildContext context) {
    final e = editor;
    void update(VoidCallback change) => e._update(change);
    final report = e._kind == RoutineKind.report;
    return TmsFormSection(
      label: context.tr('admin.routines.late'),
      helper: e._lateAllowed && e._lateDays > 0
          ? context.plural('admin.routines.late_days_hint', e._lateDays)
          : null,
      child: DesignSection(
        children: [
          AdminSwitch(
            title: context.tr(
              e._lateAllowed
                  ? 'admin.routines.late_flag'
                  : 'admin.routines.late_block',
            ),
            value: e._lateAllowed,
            onChanged: (v) => update(() => e._lateAllowed = v),
          ),
          if (e._lateAllowed)
            DesignTile(
              title: context.tr('admin.routines.late_days'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: context.tr('admin.routines.remove'),
                    onPressed: e._lateDays == 0
                        ? null
                        : () => update(() => e._lateDays--),
                    icon: const Icon(TmsIcons.minus, size: 18),
                  ),
                  Text(
                    '${e._lateDays}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('admin.routines.add_question'),
                    onPressed: e._lateDays >= 14
                        ? null
                        : () => update(() => e._lateDays++),
                    icon: const Icon(TmsIcons.add, size: 18),
                  ),
                ],
              ),
            ),
          if (report)
            AdminSwitch(
              title: context.tr('admin.routines.review_manager'),
              value: e._review,
              onChanged: (v) => update(() => e._review = v),
            ),
          AdminSwitch(
            title: context.tr('admin.routines.attachments'),
            value: e._attachments,
            onChanged: (v) => update(() => e._attachments = v),
          ),
        ],
      ),
    );
  }
}

class _Questions extends StatelessWidget {
  const _Questions({required this.questions, required this.onChanged});
  final List<_Question> questions;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => TmsFormSection(
    label: context.tr('admin.routines.questions'),
    helper: context.tr('admin.routines.questions_hint'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final (i, q) in questions.indexed)
          DesignCard(
            key: ObjectKey(q),
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TmsTextField(
                        label:
                            '${context.tr('admin.routines.question')} ${i + 1}',
                        controller: q.label,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('admin.routines.remove'),
                      onPressed: questions.length == 1
                          ? null
                          : () {
                              questions.removeAt(i).dispose();
                              onChanged();
                            },
                      icon: const Icon(TmsIcons.delete, size: 18),
                    ),
                  ],
                ),
                TmsChipRow(
                  padding: 0,
                  children: [
                    for (final t in RoutineFieldType.values)
                      TmsChip(
                        label: context.tr('admin.routines.types.${t.name}'),
                        compact: true,
                        selected: q.type == t,
                        onTap: () {
                          q.type = t;
                          onChanged();
                        },
                      ),
                  ],
                ),
                if (q.type == RoutineFieldType.choice)
                  TmsTextField(
                    label: context.tr('admin.routines.options'),
                    controller: q.options,
                  ),
                AdminSwitch(
                  title: context.tr('admin.routines.required'),
                  value: q.required,
                  onChanged: (v) {
                    q.required = v;
                    onChanged();
                  },
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              questions.add(_Question.from(const RoutineField(label: '')));
              onChanged();
            },
            icon: const Icon(TmsIcons.add, size: 18),
            label: Text(context.tr('admin.routines.add_question')),
          ),
        ),
      ],
    ),
  );
}
