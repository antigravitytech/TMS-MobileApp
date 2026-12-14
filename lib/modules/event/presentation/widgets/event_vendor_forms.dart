part of 'live_event_vendor_board.dart';

Future<void> _showVendorForm(
  BuildContext context,
  String workspaceId, [
  WorkspaceRecord? vendor,
]) => designSheet<void>(
  context,
  title: context.tr(
    vendor == null ? 'event.live.vendor_add_title' : 'event.live.vendor_edit',
  ),
  builder: (_) => _VendorForm(workspaceId: workspaceId, vendor: vendor),
);

/// The web's vendor dialog: business name, a category tile grid, contact
/// details, stage, money, arrival time, star rating and what they provide.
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
    for (final key in ['contact_name', 'phone', 'email'])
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
      : widget.vendor == null
      ? 'catering'
      : 'other';
  late String _status =
      eventVendorStatuses.contains(widget.vendor?.fields['stage'])
      ? widget.vendor!.fields['stage']!
      : 'enquiry';
  late DateTime? _due = widget.vendor?.date;
  late TimeOfDay? _arrival = _parseTime(widget.vendor?.fields['arrival_time']);
  late int _rating = (int.tryParse(widget.vendor?.fields['rating'] ?? '') ?? 0)
      .clamp(0, 5);
  Object? _error;

  static TimeOfDay? _parseTime(String? value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value ?? '');
    if (match == null) return null;
    final hour = int.parse(match[1]!), minute = int.parse(match[2]!);
    return hour < 24 && minute < 60
        ? TimeOfDay(hour: hour, minute: minute)
        : null;
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save(EventVendorBoard controller) => _submit(() {
    String value(String key) => _fields[key]!.text;
    String two(int n) => n.toString().padLeft(2, '0');
    return controller.save((
      name: value('name'),
      category: _category,
      status: _status,
      contact: value('contact_name'),
      phone: value('phone'),
      email: value('email'),
      quote: value('quote'),
      due: _due,
      arrival: switch (_arrival) {
        final time? => '${two(time.hour)}:${two(time.minute)}',
        null => '',
      },
      notes: value('notes'),
      rating: _rating == 0 ? '' : '$_rating',
    ), original: widget.vendor);
  }, 'event.live.vendor_saved');

  Future<void> _submit(Future<void> Function() action, String done) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await action();
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr(done));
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
    final confirmed = await showTmsConfirmDialog(
      context,
      title: context.tr(
        'event.live.vendor_remove_confirm',
        namedArgs: {'name': vendor.title},
      ),
      message: context.tr('event.live.vendor_remove_body'),
      confirmLabel: context.tr('workspaces.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (confirmed && mounted) {
      await _submit(
        () => controller.remove(vendor),
        'event.live.vendor_removed',
      );
    }
  }

  Future<void> _pickDue() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (mounted && picked != null) setState(() => _due = picked);
  }

  Future<void> _pickArrival() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrival ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (mounted && picked != null) setState(() => _arrival = picked);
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
    String label(String key) => context.tr('event.live.vendor_$key');
    Widget field(
      String key, {
      TextInputType? keyboard,
      String? hint,
      bool autofocus = false,
      int lines = 1,
    }) => TmsTextField(
      controller: _fields[key],
      label: label(key),
      hint: hint,
      enabled: ready,
      autofocus: autofocus,
      keyboardType: keyboard,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 2,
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
    final locale = context.locale.toString();
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        field(
          'name',
          hint: label('name_hint'),
          autofocus: widget.vendor == null,
        ),
        TmsFormSection(
          label: label('category'),
          child: _CategoryGrid(
            selected: _category,
            onSelect: ready ? (c) => setState(() => _category = c) : null,
          ),
        ),
        pair(
          field('contact_name'),
          field('phone', keyboard: TextInputType.phone),
        ),
        field('email', keyboard: TextInputType.emailAddress),
        TmsDropdownField<String>(
          label: label('status'),
          value: _status,
          options: eventVendorStatuses,
          format: (s) => context.tr('event.vendor_stages.$s'),
          onChanged: ready ? (s) => setState(() => _status = s) : null,
        ),
        field(
          'quote',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        TmsFormSection(
          label: label('due'),
          child: TmsPickerBox(
            icon: TmsIcons.calendar,
            text: _due == null
                ? label('due_pick')
                : DateFormat.yMMMd(locale).format(_due!),
            onTap: ready ? _pickDue : () {},
            onClear: _due == null || !ready
                ? null
                : () => setState(() => _due = null),
            clearLabel: label('clear_due'),
          ),
        ),
        pair(
          TmsFormSection(
            label: label('arrival_time'),
            child: TmsPickerBox(
              icon: TmsIcons.clock,
              text: _arrival?.format(context) ?? label('arrival_pick'),
              onTap: ready ? _pickArrival : () {},
              onClear: _arrival == null || !ready
                  ? null
                  : () => setState(() => _arrival = null),
              clearLabel: label('clear_arrival'),
            ),
          ),
          TmsFormSection(
            label: label('rating'),
            child: _StarRating(
              value: _rating,
              onChanged: ready ? (n) => setState(() => _rating = n) : null,
            ),
          ),
        ),
        field('notes', hint: label('notes_hint'), lines: 3),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              _errorMessage(context, error),
              style: const TextStyle(color: DesignColor.red),
            ),
          ),
        TmsButton(
          label: label('save'),
          busy: !ready && state.hasValue,
          onPressed: ready ? () => _save(controller) : null,
        ),
        if (history.isNotEmpty) _PaymentHistory(history),
        if (widget.vendor case final vendor?)
          DesignButton(
            label('remove'),
            icon: TmsIcons.delete,
            secondary: true,
            onPressed: ready ? () => _remove(controller, vendor) : null,
          ),
      ],
    );
  }
}
