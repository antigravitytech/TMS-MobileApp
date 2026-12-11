part of 'live_event_board.dart';

Future<void> showEventTodoForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('event.live.add_todo'),
      builder: (_) => _TodoForm(workspaceId: workspaceId),
    );

Future<void> showEventNoticeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.post_notice'),
      builder: (sheet) => _EventNoticeComposer(
        workspaceId: workspaceId,
        onPosted: () {
          if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
        },
      ),
    );

class _TodoForm extends ConsumerStatefulWidget {
  const _TodoForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_TodoForm> createState() => _TodoFormState();
}

class _TodoFormState extends ConsumerState<_TodoForm> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  String? _owner;
  DateTime? _due;
  Object? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(eventBoardProvider(widget.workspaceId).notifier)
          .addTodo(_title.text, owner: _owner, due: _due, note: _note.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('event.live.todo_saved'));
        Navigator.pop(context);
      }
    } on Exception catch (failure) {
      if (mounted) setState(() => _error = failure);
    }
  }

  Future<void> _pickDue() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: _due ?? today.add(const Duration(days: 7)),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 3),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null) setState(() => _due = day);
  }

  @override
  Widget build(BuildContext c) {
    final provider = eventBoardProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    final members = eventMembersProvider(widget.workspaceId);
    final due = _due;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final failure?)
          _loadFeedback(c, failure, () => ref.invalidate(provider)),
        if (_error case final failure? when failure != EventBoardError.todo)
          Semantics(
            liveRegion: true,
            child: DesignLabel(eventBoardError(c, failure)),
          ),
        TmsTextField(
          label: c.tr('event.live.todo_title'),
          hint: c.tr('event.checklist.hint'),
          controller: _title,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.next,
          errorText: _error == EventBoardError.todo
              ? eventBoardError(c, EventBoardError.todo)
              : null,
        ),
        TmsFormSection(
          label: c.tr('event.live.todo_owner'),
          child: ref
              .watch(members)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) =>
                    _loadFeedback(c, error, () => ref.invalidate(members)),
                data: (people) => TmsMemberPicker(
                  title: c.tr('event.live.todo_owner'),
                  people: people,
                  selected: {?_owner},
                  multiple: false,
                  meId: ref.watch(accountSessionProvider.select((a) => a?.id)),
                  onInvite: ref.watch(canManageWorkspaceProvider)
                      ? () => showInviteSheet(c)
                      : null,
                  enabled: ready,
                  onChanged: (ids) => setState(() => _owner = ids.firstOrNull),
                ),
              ),
        ),
        TmsFormSection(
          label: c.tr('event.live.due'),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: TmsPickerBox(
                  icon: TmsIcons.calendar,
                  text: due == null
                      ? c.tr('event.live.no_due')
                      : DateFormat.yMMMd(c.locale.toString()).format(due),
                  onTap: () {
                    if (ready) _pickDue();
                  },
                ),
              ),
              if (due != null)
                IconButton(
                  tooltip: c.tr('event.live.clear_due'),
                  icon: const Icon(TmsIcons.close, size: 16),
                  onPressed: () => setState(() => _due = null),
                ),
            ],
          ),
        ),
        TmsTextField(
          label: c.tr('event.live.note'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(
          label: c.tr('event.live.add_todo'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}

/// Posts an event notice; shown on the Notices tab.
class _EventNoticeComposer extends ConsumerStatefulWidget {
  const _EventNoticeComposer({required this.workspaceId, this.onPosted});

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<_EventNoticeComposer> createState() =>
      _EventNoticeComposerState();
}

class _EventNoticeComposerState extends ConsumerState<_EventNoticeComposer> {
  Object? _error;

  Future<bool> _post(String text) async {
    setState(() => _error = null);
    try {
      await ref
          .read(eventBoardProvider(widget.workspaceId).notifier)
          .postNotice(text);
      if (mounted) {
        designToast(context, context.tr('specials.notice_posted'));
        widget.onPosted?.call();
      }
      return true;
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = eventBoardProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(eventBoardError(context, error)),
          ),
        SpecialCompose(
          hint: context.tr('specials.notice_hint'),
          action: context.tr('specials.post'),
          enabled:
              !snapshot.isLoading && snapshot.asData?.value.saving == false,
          onSend: _post,
        ),
      ],
    );
  }
}
