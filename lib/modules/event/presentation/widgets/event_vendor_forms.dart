part of 'live_event_vendor_board.dart';

Future<void> _showVendorForm(
  BuildContext context,
  String workspaceId, [
  WorkspaceRecord? vendor,
]) => designSheet<void>(
  context,
  title: context.tr(
    vendor == null ? 'event.live.vendor_add' : 'event.live.vendor_details',
  ),
  builder: (_) => _VendorForm(workspaceId: workspaceId, vendor: vendor),
);

class _VendorForm extends ConsumerStatefulWidget {
  const _VendorForm({required this.workspaceId, required this.vendor});

  final String workspaceId;
  final WorkspaceRecord? vendor;

  @override
  ConsumerState<_VendorForm> createState() => _VendorFormState();
}

class _VendorFormState extends ConsumerState<_VendorForm> {
  late final _fields = {
    'name': TextEditingController(text: widget.vendor?.title),
    for (final key in [
      'contact_name',
      'phone',
      'email',
      'arrival_time',
      'rating',
    ])
      key: TextEditingController(text: widget.vendor?.fields[key]),
    'notes': TextEditingController(text: widget.vendor?.notes),
    'quote': TextEditingController(
      text: widget.vendor == null || widget.vendor!.amount == 0
          ? ''
          : (widget.vendor!.amount / 100).toStringAsFixed(2),
    ),
  };
  late String _category =
      eventVendorCategories.contains(widget.vendor?.fields['category'])
      ? widget.vendor!.fields['category']!
      : 'other';
  late String _status =
      eventVendorStatuses.contains(widget.vendor?.fields['stage'])
      ? widget.vendor!.fields['stage']!
      : 'enquiry';
  late DateTime? _due = widget.vendor?.date;
  Object? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save(EventVendorBoard controller) => _submit(() {
    String value(String key) => _fields[key]!.text;
    return controller.save((
      name: value('name'),
      category: _category,
      status: _status,
      contact: value('contact_name'),
      phone: value('phone'),
      email: value('email'),
      quote: value('quote'),
      due: _due,
      arrival: value('arrival_time'),
      notes: value('notes'),
      rating: value('rating'),
    ), original: widget.vendor);
  });

  Future<void> _submit(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await action();
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _remove(
    EventVendorBoard controller,
    WorkspaceRecord vendor,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('event.live.vendor_remove')),
        content: Text(
          dialog.tr(
            'event.live.vendor_remove_confirm',
            namedArgs: {'name': vendor.title},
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
    if (confirmed == true && mounted) {
      await _submit(() => controller.remove(vendor));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = eventVendorBoardProvider(widget.workspaceId);
    final state = ref.watch(provider);
    final ready = !state.isLoading && state.asData?.value.saving == false;
    final controller = ref.read(provider.notifier);
    final history =
        state.value?.snapshot.payments[widget.vendor?.id] ??
        const <DashboardJson>[];
    Widget field(String key, {TextInputType? keyboard, int lines = 1}) =>
        TextField(
          controller: _fields[key],
          enabled: ready,
          keyboardType: keyboard,
          maxLines: lines,
          decoration: InputDecoration(
            labelText: context.tr('event.live.vendor_$key'),
          ),
        );
    Widget picker({
      required String label,
      required String value,
      required List<String> options,
      required String Function(String) display,
      required ValueChanged<String> change,
    }) => DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option, child: Text(display(option))),
      ],
      onChanged: ready
          ? (option) {
              if (option != null) setState(() => change(option));
            }
          : null,
    );
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_errorMessage(context, error)),
          ),
        field('name'),
        picker(
          label: context.tr('event.live.vendor_category'),
          value: _category,
          options: eventVendorCategories,
          display: (option) => context.tr('event.vendor_categories.$option'),
          change: (option) => _category = option,
        ),
        picker(
          label: context.tr('event.live.vendor_status'),
          value: _status,
          options: eventVendorStatuses,
          display: (option) => context.tr(
            option == 'paid' ? 'event.paid' : 'event.vendor_stages.$option',
          ),
          change: (option) => _status = option,
        ),
        field('contact_name'),
        field('phone', keyboard: TextInputType.phone),
        field('email', keyboard: TextInputType.emailAddress),
        field(
          'quote',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: ready
                    ? () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _due ?? DateTime.now(),
                          firstDate: DateTime(1900),
                          lastDate: DateTime(2200),
                        );
                        if (mounted && picked != null) {
                          setState(() => _due = picked);
                        }
                      }
                    : null,
                child: Text(
                  _due == null
                      ? context.tr('event.live.vendor_due')
                      : DateFormat.yMMMd(
                          context.locale.toString(),
                        ).format(_due!),
                ),
              ),
            ),
            if (_due != null)
              TextButton(
                onPressed: ready ? () => setState(() => _due = null) : null,
                child: Text(context.tr('event.live.vendor_clear_due')),
              ),
          ],
        ),
        field('arrival_time'),
        field('notes', lines: 2),
        field('rating', keyboard: TextInputType.number),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: ready ? () => _save(controller) : null,
        ),
        if (history.isNotEmpty) ...[
          DesignLabel(context.tr('event.live.vendor_history')),
          for (final payment in history)
            ListTile(
              title: Text(_money(context, dashboardKobo(payment['amount']))),
              subtitle: payment['note'] is String
                  ? Text(payment['note'] as String)
                  : null,
            ),
        ],
        if (widget.vendor case final vendor?)
          TextButton(
            onPressed: ready ? () => _remove(controller, vendor) : null,
            child: Text(context.tr('event.live.vendor_remove')),
          ),
      ],
    );
  }
}
