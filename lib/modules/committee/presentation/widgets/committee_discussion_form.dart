part of 'committee_add_sheet.dart';

class _CommitteeDiscussionForm extends ConsumerStatefulWidget {
  const _CommitteeDiscussionForm({
    required this.workspaceId,
    required this.section,
  });

  final String workspaceId;
  final WorkspaceSection section;

  @override
  ConsumerState<_CommitteeDiscussionForm> createState() =>
      _CommitteeDiscussionFormState();
}

class _CommitteeDiscussionFormState
    extends ConsumerState<_CommitteeDiscussionForm> {
  final _text = TextEditingController();
  final _options = TextEditingController();
  Object? _error;

  bool get _decision => widget.section == WorkspaceSection.decisions;

  @override
  void dispose() {
    _text.dispose();
    _options.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final board = ref.read(committeeBoardProvider(widget.workspaceId).notifier);
    try {
      if (_decision) {
        await board.createDecision(_text.text, _options.text);
      } else {
        await board.postMinutes(_text.text);
      }
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = committeeBoardProvider(widget.workspaceId);
    final board = ref.watch(provider);
    final busy = board.isLoading || board.value?.saving == true;
    final hasDecision =
        _decision &&
        board.value?.workspace.items(WorkspaceSection.decisions).isNotEmpty ==
            true;
    if (hasDecision) {
      return DesignLabel(context.tr('committee.live.existing_decision'));
    }
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (board.error case final error?) ...[
          DesignLabel(committeeSaveError(context, error)),
          OutlinedButton(
            onPressed: () => ref.invalidate(provider),
            child: Text(context.tr('workspaces.try_again')),
          ),
        ],
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(committeeSaveError(context, error)),
          ),
        TextField(
          controller: _text,
          enabled: !busy,
          minLines: _decision ? 1 : 4,
          maxLines: _decision ? 1 : 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: context.tr(
              _decision ? 'committee.live.question' : 'committee.tabs.minutes',
            ),
          ),
        ),
        if (_decision)
          TextField(
            controller: _options,
            enabled: !busy,
            minLines: 3,
            maxLines: 7,
            decoration: InputDecoration(
              labelText: context.tr('committee.live.options'),
              helperText: context.tr('committee.live.options_hint'),
            ),
          ),
        DesignButton(
          context.tr(
            _decision
                ? 'committee.live.start_poll'
                : 'committee.live.post_minutes',
          ),
          onPressed:
              busy ||
                  board.value == null ||
                  _error == CommitteeInputError.existingDecision
              ? null
              : _save,
        ),
      ],
    );
  }
}
