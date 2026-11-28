part of '../live_alumni_dues_screen.dart';

Future<void> _showAlumniNoticeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.post_notice'),
      builder: (sheet) => _AlumniNoticeComposer(
        workspaceId: workspaceId,
        onPosted: () {
          if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
        },
      ),
    );

Future<void> _showAlumniPollForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.new_poll'),
      builder: (_) => _AlumniPollForm(workspaceId: workspaceId),
    );

/// Posts a class notice; shown on the Notices tab and from Quick add.
class _AlumniNoticeComposer extends ConsumerStatefulWidget {
  const _AlumniNoticeComposer({required this.workspaceId, this.onPosted});

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<_AlumniNoticeComposer> createState() =>
      _AlumniNoticeComposerState();
}

class _AlumniNoticeComposerState extends ConsumerState<_AlumniNoticeComposer> {
  Object? _error;

  Future<bool> _post(AlumniDuesController controller, String text) async {
    setState(() => _error = null);
    try {
      await controller.postNotice(text);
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
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_duesError(context, error)),
          ),
        SpecialCompose(
          hint: context.tr('specials.notice_hint'),
          action: context.tr('specials.post'),
          enabled:
              !snapshot.isLoading && snapshot.asData?.value.saving == false,
          onSend: (text) => _post(ref.read(provider.notifier), text),
        ),
      ],
    );
  }
}

/// Starts the class poll: a question and two to eight options.
class _AlumniPollForm extends ConsumerStatefulWidget {
  const _AlumniPollForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_AlumniPollForm> createState() => _AlumniPollFormState();
}

class _AlumniPollFormState extends ConsumerState<_AlumniPollForm> {
  final _question = TextEditingController();
  final _options = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _question.dispose();
    _options.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(alumniDuesProvider(widget.workspaceId).notifier)
          .createPoll(_question.text, _options.text);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final busy = snapshot.isLoading || snapshot.value?.saving == true;
    final existing =
        snapshot.value?.snapshot.workspace
            .items(WorkspaceSection.poll)
            .isNotEmpty ==
        true;
    if (existing) return DesignLabel(context.tr('alumni.live.existing_poll'));
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_duesError(context, error)),
          ),
        TextField(
          controller: _question,
          enabled: !busy,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: context.tr('alumni.live.poll_question'),
          ),
        ),
        TextField(
          controller: _options,
          enabled: !busy,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: context.tr('workspaces.options_per_line'),
            alignLabelWithHint: true,
          ),
        ),
        FilledButton(
          onPressed: busy || snapshot.value == null ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}

Future<void> _showClassmateForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('alumni.live.add_classmate'),
      builder: (_) => _AlumniNameForm(
        workspaceId: workspaceId,
        label: 'alumni.live.classmate_name',
        note: 'alumni.live.classmate_note',
        save: (controller, name) => controller.addClassmate(name),
      ),
    );

/// A one-field form that saves a name through the Alumni controller.
class _AlumniNameForm extends ConsumerStatefulWidget {
  const _AlumniNameForm({
    required this.workspaceId,
    required this.label,
    required this.save,
    this.note,
  });

  final String workspaceId, label;
  final String? note;
  final Future<void> Function(AlumniDuesController, String) save;

  @override
  ConsumerState<_AlumniNameForm> createState() => _AlumniNameFormState();
}

class _AlumniNameFormState extends ConsumerState<_AlumniNameForm> {
  final _name = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await widget.save(
        ref.read(alumniDuesProvider(widget.workspaceId).notifier),
        _name.text,
      );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final busy = snapshot.isLoading || snapshot.value?.saving == true;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_duesError(context, error)),
          ),
        if (widget.note case final note?) DesignLabel(context.tr(note)),
        TextField(
          controller: _name,
          enabled: !busy,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(labelText: context.tr(widget.label)),
        ),
        FilledButton(
          onPressed: busy || snapshot.value == null ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}
