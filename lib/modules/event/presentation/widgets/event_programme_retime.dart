part of 'live_event_programme_screen.dart';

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
  final confirmed = await showTmsConfirmDialog(
    context,
    title: context.tr(
      'event.live.programme_remove_confirm',
      namedArgs: {'title': item.title},
    ),
    message: context.tr('event.live.programme_remove_body'),
    confirmLabel: context.tr('workspaces.remove'),
    icon: TmsIcons.delete,
    destructive: true,
  );
  if (confirmed && context.mounted) {
    await _runProgrammeAction(context, () => controller.remove(item));
  }
}

/// Lines every item up back to back from a start time.
class _RetimeForm extends ConsumerStatefulWidget {
  const _RetimeForm({required this.workspaceId, required this.start});
  final String workspaceId;
  final String? start;

  @override
  ConsumerState<_RetimeForm> createState() => _RetimeFormState();
}

class _RetimeFormState extends ConsumerState<_RetimeForm> {
  late TimeOfDay? _start = _programmeClock(widget.start);
  Object? _error;

  Future<void> _pick() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _start ?? const TimeOfDay(hour: 14, minute: 0),
    );
    if (mounted && picked != null) setState(() => _start = picked);
  }

  Future<void> _save(LiveEventProgramme controller) async {
    setState(() => _error = null);
    try {
      await controller.retime(_start == null ? '' : _programmeHhmm(_start!));
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('event.live.programme_retimed'));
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
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _programmeLoadError(context, error, () => ref.invalidate(provider)),
        Text(
          context.tr('event.live.programme_retime_hint'),
          style: TextStyle(color: context.muted),
        ),
        TmsFormSection(
          label: context.tr('event.live.programme_retime_from'),
          child: TmsPickerBox(
            icon: TmsIcons.clock,
            text:
                _start?.format(context) ??
                context.tr('event.live.programme_start_pick'),
            onTap: ready ? _pick : () {},
          ),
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
