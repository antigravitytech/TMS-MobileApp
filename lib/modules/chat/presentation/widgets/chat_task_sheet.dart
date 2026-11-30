part of '../conversation_screen.dart';

InputDecoration _chatFieldDecoration(BuildContext context, String label) =>
    InputDecoration(
      labelText: label,
      filled: true,
      fillColor: context.panel,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: context.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: DesignColor.purple),
      ),
    );

/// "Create a task from chat": the task is posted here as a card.
Future<ChatTaskDraft?> _showChatTaskSheet(BuildContext context) =>
    designSheet<ChatTaskDraft>(
      context,
      title: context.tr('chat.create_task_title'),
      builder: (_) => const _ChatTaskForm(),
    );

class _ChatTaskForm extends ConsumerStatefulWidget {
  const _ChatTaskForm();

  @override
  ConsumerState<_ChatTaskForm> createState() => _ChatTaskFormState();
}

class _ChatTaskFormState extends ConsumerState<_ChatTaskForm> {
  static const priorities = ['medium', 'high', 'critical', 'low'];
  final title = TextEditingController();
  final description = TextEditingController();
  String? assignee, project;
  String priority = 'medium';
  DateTime due = DateUtils.dateOnly(
    DateTime.now(),
  ).add(const Duration(days: 3));

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: due,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null && mounted) setState(() => due = day);
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(chatTaskOptionsProvider);
    final data = options.value;
    if (data == null) {
      return options.hasError
          ? DesignLabel(chatErrorMessage(context, options.error!))
          : const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            );
    }
    final chosen = assignee ?? data.people.firstOrNull?.id;
    final approver = chosen == null
        ? null
        : ref.watch(
            chatTaskApproverProvider((assigneeId: chosen, projectId: project)),
          );
    final locale = context.locale.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignLabel(context.tr('chat.create_task_hint')),
        DesignField(
          label: context.tr('common.title'),
          hint: context.tr('chat.what_needs_doing'),
          controller: title,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        DesignField(
          label: context.tr('chat.instructions'),
          hint: context.tr('chat.instructions_hint'),
          controller: description,
          lines: 3,
        ),
        DropdownButtonFormField<String>(
          initialValue: chosen,
          isExpanded: true,
          decoration: _chatFieldDecoration(
            context,
            context.tr('tasks.assignee'),
          ),
          items: [
            for (final p in data.people)
              DropdownMenuItem(value: p.id, child: Text(p.name)),
          ],
          onChanged: (id) => setState(() => assignee = id),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: pickDate,
          child: InputDecorator(
            decoration: _chatFieldDecoration(
              context,
              context.tr('chat.target_date'),
            ).copyWith(suffixIcon: const Icon(TmsIcons.calendar, size: 18)),
            child: Text(DateFormat.yMMMd(locale).format(due)),
          ),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: priority,
                isExpanded: true,
                decoration: _chatFieldDecoration(
                  context,
                  context.tr('common.priority'),
                ),
                items: [
                  for (final p in priorities)
                    DropdownMenuItem(
                      value: p,
                      child: Text(context.tr('chat.priority.$p')),
                    ),
                ],
                onChanged: (p) => setState(() => priority = p ?? priority),
              ),
            ),
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: project,
                isExpanded: true,
                decoration: _chatFieldDecoration(
                  context,
                  context.tr('common.project'),
                ),
                items: [
                  DropdownMenuItem(child: Text(context.tr('chat.no_project'))),
                  for (final (id, name) in data.projects)
                    DropdownMenuItem(
                      value: id,
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) => setState(() => project = id),
              ),
            ),
          ],
        ),
        if (approver != null)
          Row(
            spacing: 8,
            children: [
              Icon(TmsIcons.shieldTick, size: 16, color: context.muted),
              Expanded(
                child: Text(
                  context.tr(
                    'chat.approver',
                    namedArgs: {
                      'name': switch (approver) {
                        AsyncData(value: final name?) => name,
                        AsyncData() => context.tr('chat.approver_none'),
                        _ => '…',
                      },
                    },
                  ),
                  style: TextStyle(color: context.muted, fontSize: 12.5),
                ),
              ),
            ],
          ),
        DesignButton(
          context.tr('chat.create_and_post'),
          icon: TmsIcons.add,
          onPressed: title.text.trim().isEmpty || chosen == null
              ? null
              : () => Navigator.pop<ChatTaskDraft>(context, (
                  title: title.text.trim(),
                  description: description.text.trim(),
                  assigneeId: chosen,
                  dueDate: due,
                  priority: priority,
                  projectId: project,
                )),
        ),
      ],
    );
  }
}
