part of '../live_event_screen.dart';

Future<void> _showTableForm(
  BuildContext context,
  String workspaceId, [
  WorkspaceRecord? table,
]) => designSheet<void>(
  context,
  title: context.tr(
    table == null ? 'event.live.table_add' : 'event.live.table_edit',
  ),
  builder: (_) => _TableForm(workspaceId: workspaceId, table: table),
);

Future<void> _confirmTableRemoval(
  BuildContext context,
  WorkspaceRecord table,
  EventSpace controller,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(dialog.tr('event.live.table_remove')),
      content: Text(
        dialog.tr(
          'event.live.table_remove_confirm',
          namedArgs: {'name': table.title},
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
    await _runSeatingAction(context, () => controller.removeTable(table));
  }
}

class _TableForm extends ConsumerStatefulWidget {
  const _TableForm({required this.workspaceId, required this.table});

  final String workspaceId;
  final WorkspaceRecord? table;

  @override
  ConsumerState<_TableForm> createState() => _TableFormState();
}

class _TableFormState extends ConsumerState<_TableForm> {
  late final _draftId = widget.table?.id ?? EventSeatingActions.newTableId();
  late final _name = TextEditingController(text: widget.table?.title);
  late final _seats = TextEditingController(
    text: widget.table?.duration.toString() ?? '',
  );
  late final _x = TextEditingController(
    text: widget.table?.fields['px'] ?? '50',
  );
  late final _y = TextEditingController(
    text: widget.table?.fields['py'] ?? '50',
  );
  late EventTableShape _shape = widget.table?.fields['shape'] == 'long'
      ? EventTableShape.long
      : EventTableShape.round;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _seats.dispose();
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  Future<void> _save(EventSpace controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await controller.saveTable(
        draftId: _draftId,
        original: widget.table,
        name: _name.text,
        seats: _seats.text,
        shape: _shape,
        x: _x.text,
        y: _y.text,
      );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = eventSpaceProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final ready = !state.isLoading && state.asData?.value.saving == false;
    Widget field(
      TextEditingController controller,
      String label, {
      TextInputType? keyboard,
    }) => TextField(
      controller: controller,
      enabled: ready,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: context.tr(label)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (state.error case final error?)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesignLabel(_eventError(context, error)),
              OutlinedButton(
                onPressed: () => ref.invalidate(provider),
                child: Text(context.tr('workspaces.try_again')),
              ),
            ],
          ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_eventError(context, error)),
          ),
        field(_name, 'event.live.table_name'),
        field(_seats, 'event.live.table_seats', keyboard: TextInputType.number),
        DropdownButtonFormField<EventTableShape>(
          initialValue: _shape,
          decoration: InputDecoration(
            labelText: context.tr('event.live.table_shape'),
          ),
          items: [
            for (final shape in EventTableShape.values)
              DropdownMenuItem(
                value: shape,
                child: Text(
                  context.tr(
                    shape == EventTableShape.round
                        ? 'workspaces.round_table'
                        : 'workspaces.long_table',
                  ),
                ),
              ),
          ],
          onChanged: ready
              ? (shape) => setState(() => _shape = shape ?? _shape)
              : null,
        ),
        field(
          _x,
          'event.live.table_x',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        field(
          _y,
          'event.live.table_y',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}
