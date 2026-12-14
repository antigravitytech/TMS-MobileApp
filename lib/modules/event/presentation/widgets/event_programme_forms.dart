part of 'live_event_programme_screen.dart';

Future<void> _showProgrammeForm(
  BuildContext context,
  String workspaceId, [
  EventProgrammeItem? item,
]) => designSheet<void>(
  context,
  title: context.tr(
    item == null
        ? 'event.live.programme_add_title'
        : 'event.live.programme_edit_title',
  ),
  builder: (_) => _ProgrammeForm(workspaceId: workspaceId, item: item),
);

TimeOfDay? _programmeClock(String? start) =>
    switch (eventProgrammeTime(start)) {
      final time? => TimeOfDay.fromDateTime(time),
      null => null,
    };

String _programmeHhmm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// The colour of each part of the day, as on the web.
Color _segmentTone(BuildContext context, EventProgrammeSegment segment) =>
    switch (segment) {
      EventProgrammeSegment.before => context.muted,
      EventProgrammeSegment.ceremony => DesignColor.purple,
      EventProgrammeSegment.reception => DesignColor.amber,
      EventProgrammeSegment.after => DesignColor.blue,
    };

/// The web's "Add to the programme" dialog. A new item follows the last
/// one: same part of the day and place, starting when it ends.
class _ProgrammeForm extends ConsumerStatefulWidget {
  const _ProgrammeForm({required this.workspaceId, required this.item});
  final String workspaceId;
  final EventProgrammeItem? item;

  @override
  ConsumerState<_ProgrammeForm> createState() => _ProgrammeFormState();
}

class _ProgrammeFormState extends ConsumerState<_ProgrammeForm> {
  late final EventProgrammeItem? _last = ref
      .read(liveEventProgrammeProvider(widget.workspaceId))
      .value
      ?.items
      .lastOrNull;
  late final _fields = {
    'title': TextEditingController(text: widget.item?.title),
    'duration': TextEditingController(text: '${widget.item?.duration ?? 15}'),
    'location': TextEditingController(
      text: widget.item?.location ?? _last?.location,
    ),
    'owner': TextEditingController(text: widget.item?.owner),
    'notes': TextEditingController(text: widget.item?.notes),
  };
  late var _segment =
      widget.item?.segment ?? _last?.segment ?? EventProgrammeSegment.reception;
  late TimeOfDay? _start = widget.item == null
      ? _afterLast()
      : _programmeClock(widget.item!.start);
  late var _vendorId = widget.item?.vendorId ?? '';
  late var _public = widget.item?.public ?? true;
  Object? _error;

  TimeOfDay _afterLast() {
    final end = eventProgrammeTime(
      _last?.start,
    )?.add(Duration(minutes: _last!.duration));
    return end == null
        ? const TimeOfDay(hour: 14, minute: 0)
        : TimeOfDay.fromDateTime(end);
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _pickStart() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _start ?? const TimeOfDay(hour: 14, minute: 0),
    );
    if (mounted && picked != null) setState(() => _start = picked);
  }

  Future<void> _save(LiveEventProgramme controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    String value(String key) => _fields[key]!.text;
    try {
      await controller.save((
        title: value('title'),
        segment: _segment,
        start: _start == null ? '' : _programmeHhmm(_start!),
        duration: value('duration'),
        location: value('location'),
        owner: value('owner'),
        vendorId: _vendorId.isEmpty ? null : _vendorId,
        notes: value('notes'),
        public: _public,
      ), original: widget.item);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('event.live.programme_saved'));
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
    String label(String key) => context.tr('event.live.programme_$key');
    Widget field(
      String key, {
      String? hint,
      int lines = 1,
      TextInputType? keyboard,
      bool autofocus = false,
    }) => TmsTextField(
      controller: _fields[key],
      label: label(key),
      hint: hint,
      enabled: ready,
      autofocus: autofocus,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      keyboardType: keyboard,
      textCapitalization: keyboard == null
          ? TextCapitalization.sentences
          : TextCapitalization.none,
    );
    Widget pair(Widget first, Widget second) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: DesignSpace.item,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
    final vendorIds = [
      '',
      ...choices.map((vendor) => vendor.id),
      if (_vendorId.isNotEmpty && !choices.any((v) => v.id == _vendorId))
        _vendorId,
    ];

    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _programmeLoadError(context, error, () => ref.invalidate(provider)),
        field(
          'title',
          hint: label('title_hint'),
          autofocus: widget.item == null,
        ),
        TmsFormSection(
          label: label('segment'),
          child: Row(
            spacing: 6,
            children: [
              for (final segment in EventProgrammeSegment.values)
                Expanded(
                  child: _SegmentTile(
                    label: context.tr('event.parts.${segment.name}'),
                    tone: _segmentTone(context, segment),
                    selected: segment == _segment,
                    onTap: ready
                        ? () => setState(() => _segment = segment)
                        : null,
                  ),
                ),
            ],
          ),
        ),
        pair(
          TmsFormSection(
            label: label('start'),
            child: TmsPickerBox(
              icon: TmsIcons.clock,
              text: _start?.format(context) ?? label('start_pick'),
              onTap: ready ? _pickStart : () {},
            ),
          ),
          field('duration', keyboard: TextInputType.number),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 6,
          children: [
            for (final minutes in [5, 15, 30, 60])
              Tooltip(
                message: context.tr(
                  'event.live.programme_duration_quick',
                  namedArgs: {'count': '$minutes'},
                ),
                child: TmsChip(
                  label: '$minutes',
                  compact: true,
                  onTap: ready
                      ? () => setState(
                          () => _fields['duration']!.text = '$minutes',
                        )
                      : null,
                ),
              ),
          ],
        ),
        pair(field('location'), field('owner', hint: label('owner_hint'))),
        TmsDropdownField<String>(
          label: label('vendor'),
          value: _vendorId,
          options: vendorIds,
          format: (id) => id.isEmpty
              ? label('no_vendor')
              : choices.where((v) => v.id == id).firstOrNull?.title ??
                    label('current_vendor'),
          onChanged: ready ? (id) => setState(() => _vendorId = id) : null,
        ),
        field('notes', lines: 3),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(label('public')),
          value: _public,
          onChanged: ready
              ? (value) => setState(() => _public = value ?? false)
              : null,
        ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              _programmeError(context, error),
              style: const TextStyle(color: DesignColor.red),
            ),
          ),
        TmsButton(
          label: context.tr('workspaces.save'),
          busy: state.asData?.value.saving == true,
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}

/// One part of the day; the chosen one takes that part's colour.
class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    required this.label,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color tone;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? tone.withValues(alpha: .18) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? tone : context.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 40,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? context.foreground : context.muted,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
