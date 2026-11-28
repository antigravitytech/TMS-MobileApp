part of 'live_event_programme_screen.dart';

Future<void> _showProgrammeForm(
  BuildContext context,
  String workspaceId, [
  EventProgrammeItem? item,
]) => designSheet<void>(
  context,
  title: context.tr(
    item == null
        ? 'workspaces.sections.programme.add'
        : 'event.live.programme_action.edit',
  ),
  builder: (_) => _ProgrammeForm(workspaceId: workspaceId, item: item),
);

Future<void> _showRetimeForm(
  BuildContext context,
  String workspaceId,
  String? start,
) => designSheet<void>(
  context,
  title: context.tr('event.live.programme_retime'),
  builder: (_) => _RetimeForm(workspaceId: workspaceId, start: start),
);

Future<void> _confirmProgrammeRemoval(
  BuildContext context,
  EventProgrammeItem item,
  LiveEventProgramme controller,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.tr('event.live.programme_action.remove')),
      content: Text(
        dialog.tr(
          'event.live.programme_remove_confirm',
          namedArgs: {'title': item.title},
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(dialog.tr('workspaces.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(dialog.tr('workspaces.remove')),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    await _runProgrammeAction(context, () => controller.remove(item));
  }
}

class _ProgrammeForm extends ConsumerStatefulWidget {
  const _ProgrammeForm({required this.workspaceId, required this.item});
  final String workspaceId;
  final EventProgrammeItem? item;

  @override
  ConsumerState<_ProgrammeForm> createState() => _ProgrammeFormState();
}

class _ProgrammeFormState extends ConsumerState<_ProgrammeForm> {
  late final _fields = {
    'title': TextEditingController(text: widget.item?.title),
    'start': TextEditingController(text: widget.item?.start),
    'duration': TextEditingController(text: widget.item?.duration.toString()),
    'location': TextEditingController(text: widget.item?.location),
    'owner': TextEditingController(text: widget.item?.owner),
    'notes': TextEditingController(text: widget.item?.notes),
  };
  late var _segment = widget.item?.segment ?? EventProgrammeSegment.before;
  late var _vendorId = widget.item?.vendorId ?? '';
  late var _public = widget.item?.public ?? false;
  Object? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save(LiveEventProgramme controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    String value(String key) => _fields[key]!.text;
    try {
      await controller.save((
        title: value('title'),
        segment: _segment,
        start: value('start'),
        duration: value('duration'),
        location: value('location'),
        owner: value('owner'),
        vendorId: _vendorId.isEmpty ? null : _vendorId,
        notes: value('notes'),
        public: _public,
      ), original: widget.item);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = liveEventProgrammeProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final vendors = ref.watch(eventVendorBoardProvider(widget.workspaceId));
    final choices =
        vendors.value?.snapshot.workspace
            .items(WorkspaceSection.vendors)
            .toList() ??
        const [];
    final ready = !state.isLoading && state.asData?.value.saving == false;
    Widget field(String key, {int lines = 1, TextInputType? keyboard}) =>
        TextField(
          controller: _fields[key],
          enabled: ready,
          maxLines: lines,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: context.tr('event.live.programme_$key'),
          ),
        );

    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _programmeLoadError(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_programmeError(context, error)),
          ),
        field('title'),
        DropdownButtonFormField<EventProgrammeSegment>(
          initialValue: _segment,
          decoration: InputDecoration(
            labelText: context.tr('event.live.programme_segment'),
          ),
          items: [
            for (final segment in EventProgrammeSegment.values)
              DropdownMenuItem(
                value: segment,
                child: Text(context.tr('event.parts.${segment.name}')),
              ),
          ],
          onChanged: ready
              ? (segment) {
                  if (segment != null) setState(() => _segment = segment);
                }
              : null,
        ),
        field('start'),
        field('duration', keyboard: TextInputType.number),
        field('location'),
        field('owner'),
        DropdownButtonFormField<String>(
          initialValue: _vendorId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.tr('event.live.programme_vendor'),
          ),
          items: [
            DropdownMenuItem(
              value: '',
              child: Text(context.tr('event.live.programme_no_vendor')),
            ),
            for (final vendor in choices)
              DropdownMenuItem(
                value: vendor.id,
                child: Text(vendor.title, overflow: TextOverflow.ellipsis),
              ),
            if (_vendorId.isNotEmpty &&
                !choices.any((vendor) => vendor.id == _vendorId))
              DropdownMenuItem(
                value: _vendorId,
                child: Text(context.tr('event.live.programme_current_vendor')),
              ),
          ],
          onChanged: ready
              ? (vendor) {
                  if (vendor != null) setState(() => _vendorId = vendor);
                }
              : null,
        ),
        field('notes', lines: 2),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('workspaces.public_programme')),
          value: _public,
          onChanged: ready ? (value) => setState(() => _public = value) : null,
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}

class _RetimeForm extends ConsumerStatefulWidget {
  const _RetimeForm({required this.workspaceId, required this.start});
  final String workspaceId;
  final String? start;

  @override
  ConsumerState<_RetimeForm> createState() => _RetimeFormState();
}

class _RetimeFormState extends ConsumerState<_RetimeForm> {
  late final _start = TextEditingController(text: widget.start);
  Object? _error;

  @override
  void dispose() {
    _start.dispose();
    super.dispose();
  }

  Future<void> _save(LiveEventProgramme controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await controller.retime(_start.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = liveEventProgrammeProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final ready = !state.isLoading && state.asData?.value.saving == false;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _programmeLoadError(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_programmeError(context, error)),
          ),
        TextField(
          controller: _start,
          enabled: ready,
          decoration: InputDecoration(
            labelText: context.tr('event.live.programme_start'),
          ),
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}
