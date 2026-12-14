part of 'committee_add_sheet.dart';

/// The web's "Add action item" dialog: the action, an owner picked from
/// the committee's members, a due date and a note.
class _ActionForm extends ConsumerStatefulWidget {
  const _ActionForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_ActionForm> createState() => _ActionFormState();
}

class _ActionFormState extends ConsumerState<_ActionForm> {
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
          .read(committeeBoardProvider(widget.workspaceId).notifier)
          .add(
            CommitteeDraft(
              section: WorkspaceSection.actions,
              title: _title.text,
              date: _due,
              owner: _owner ?? '',
              note: _note.text,
            ),
          );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('committee.form.action_added'));
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final provider = committeeBoardProvider(widget.workspaceId);
    final board = ref.watch(provider);
    final saving = board.value?.saving == true;
    final ready = board.hasValue && !saving && !board.isLoading;
    final members = committeeMembersProvider(widget.workspaceId);
    String label(String key) => c.tr('committee.form.$key');
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (board.error case final error?)
          committeeLoadFeedback(c, error, () => ref.invalidate(provider)),
        TmsTextField(
          label: label('action'),
          hint: label('action_hint'),
          controller: _title,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          errorText: _error == CommitteeInputError.title
              ? committeeSaveError(c, CommitteeInputError.title)
              : null,
        ),
        TmsFormSection(
          label: label('owner'),
          child: ref
              .watch(members)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => committeeLoadFeedback(
                  c,
                  error,
                  () => ref.invalidate(members),
                ),
                data: (people) => TmsMemberPicker(
                  title: label('owner'),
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
          label: label('due'),
          child: TmsDateBox(
            value: _due,
            empty: label('no_due'),
            enabled: ready,
            onPicked: (day) => setState(() => _due = day),
            onClear: _due == null ? null : () => setState(() => _due = null),
          ),
        ),
        TmsTextField(
          label: label('note'),
          hint: label('note_hint'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (_error case final error? when error != CommitteeInputError.title)
          _formError(c, error),
        TmsButton(
          label: c.tr('committee.live.add_action'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}

/// Takes the minutes. Lines that give someone a job ("Chinwe to get
/// quotes") can become action items later, from the posted minutes.
class _MinutesForm extends ConsumerStatefulWidget {
  const _MinutesForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_MinutesForm> createState() => _MinutesFormState();
}

class _MinutesFormState extends ConsumerState<_MinutesForm> {
  final _text = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(committeeBoardProvider(widget.workspaceId).notifier)
          .postMinutes(_text.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('committee.form.minutes_saved'));
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final provider = committeeBoardProvider(widget.workspaceId);
    final board = ref.watch(provider);
    final saving = board.value?.saving == true;
    final ready = board.hasValue && !saving && !board.isLoading;
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (board.error case final error?)
          committeeLoadFeedback(c, error, () => ref.invalidate(provider)),
        TmsTextField(
          label: c.tr('committee.form.minutes'),
          hint: c.tr('committee.form.minutes_hint'),
          controller: _text,
          enabled: ready,
          autofocus: true,
          minLines: 6,
          maxLines: 14,
          textCapitalization: TextCapitalization.sentences,
          errorText: _error == CommitteeInputError.minutes
              ? committeeSaveError(c, CommitteeInputError.minutes)
              : null,
        ),
        if (_error case final error? when error != CommitteeInputError.minutes)
          _formError(c, error),
        TmsButton(
          label: c.tr('committee.form.save_minutes'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}
