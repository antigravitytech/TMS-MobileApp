part of '../live_estate_screen.dart';

/// A field of [_EstateForm]: copy key, keyboard and line count.
typedef _EstateField = ({String label, TextInputType? keyboard, int lines});

Future<void> _showLevyForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('estate.add_house').replaceFirst('+ ', ''),
      builder: (_) => _EstateForm(
        workspaceId: workspaceId,
        fields: const [
          (label: 'estate.live.house', keyboard: null, lines: 1),
          (
            label: 'estate.live.levy_amount',
            keyboard: TextInputType.numberWithOptions(decimal: true),
            lines: 1,
          ),
        ],
        save: (space, values) => space.addLevy(values[0], values[1]),
      ),
    );

Future<void> _showIssueForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.report_issue'),
      builder: (_) => _EstateForm(
        workspaceId: workspaceId,
        fields: const [(label: 'estate.issues.hint', keyboard: null, lines: 2)],
        save: (space, values) => space.addIssue(values[0]),
      ),
    );

Future<void> _showPollForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.new_poll'),
      builder: (_) => _EstateForm(
        workspaceId: workspaceId,
        blockedWhen: (space) => space.items(WorkspaceSection.poll).isNotEmpty,
        blockedLabel: 'estate.live.existing_poll',
        fields: const [
          (label: 'estate.live.poll_question', keyboard: null, lines: 1),
          (label: 'workspaces.options_per_line', keyboard: null, lines: 4),
        ],
        save: (space, values) => space.createPoll(values[0], values[1]),
      ),
    );

Future<void> _showNoticeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.post_notice'),
      builder: (sheet) => _EstateNoticeComposer(
        workspaceId: workspaceId,
        onPosted: () {
          if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
        },
      ),
    );

/// A small form that saves its trimmed field values through [EstateSpace].
class _EstateForm extends ConsumerStatefulWidget {
  const _EstateForm({
    required this.workspaceId,
    required this.fields,
    required this.save,
    this.blockedWhen,
    this.blockedLabel,
  });

  final String workspaceId;
  final List<_EstateField> fields;
  final Future<void> Function(EstateSpace, List<String>) save;

  /// When true for the loaded space, the form shows [blockedLabel] instead.
  final bool Function(LocalWorkspace)? blockedWhen;
  final String? blockedLabel;

  @override
  ConsumerState<_EstateForm> createState() => _EstateFormState();
}

class _EstateFormState extends ConsumerState<_EstateForm> {
  late final _controllers = [
    for (final _ in widget.fields) TextEditingController(),
  ];
  Object? _error;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await widget.save(
        ref.read(estateSpaceProvider(widget.workspaceId).notifier),
        [for (final controller in _controllers) controller.text],
      );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = estateSpaceProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final busy = snapshot.isLoading || snapshot.value?.saving == true;
    final space = snapshot.value?.snapshot.workspace;
    if (space != null && widget.blockedWhen?.call(space) == true) {
      return DesignLabel(context.tr(widget.blockedLabel!));
    }
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _estateLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_estateError(context, error)),
          ),
        for (final (i, field) in widget.fields.indexed)
          TextField(
            controller: _controllers[i],
            enabled: !busy,
            autofocus: i == 0,
            keyboardType: field.keyboard,
            minLines: field.lines,
            maxLines: field.lines == 1 ? 1 : field.lines + 4,
            decoration: InputDecoration(
              labelText: context.tr(field.label),
              alignLabelWithHint: field.lines > 1,
            ),
          ),
        FilledButton(
          onPressed: busy || space == null ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}

/// Posts an estate notice; shown on the Notices tab and from Quick add.
class _EstateNoticeComposer extends ConsumerStatefulWidget {
  const _EstateNoticeComposer({required this.workspaceId, this.onPosted});

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<_EstateNoticeComposer> createState() =>
      _EstateNoticeComposerState();
}

class _EstateNoticeComposerState extends ConsumerState<_EstateNoticeComposer> {
  Object? _error;

  Future<bool> _post(String text) async {
    setState(() => _error = null);
    try {
      await ref
          .read(estateSpaceProvider(widget.workspaceId).notifier)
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
    final provider = estateSpaceProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _estateLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_estateError(context, error)),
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
