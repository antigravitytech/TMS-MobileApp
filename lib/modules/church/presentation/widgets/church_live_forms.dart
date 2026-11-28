part of '../live_church_screen.dart';

Future<void> _showServiceForm(
  BuildContext context,
  String workspaceId, {
  ChurchService? service,
}) => designSheet<void>(
  context,
  title: context.tr(
    service == null ? 'church.live.add_service' : 'church.live.edit',
  ),
  builder: (_) => _ServiceForm(workspaceId: workspaceId, service: service),
);

Future<void> _showRosterForm(
  BuildContext context,
  String workspaceId,
  ChurchService service,
) => designSheet<void>(
  context,
  title: context.tr('church.live.roster'),
  builder: (_) => _RosterForm(workspaceId: workspaceId, service: service),
);

/// Creates or edits a service's title, day, time, venue and minister.
class _ServiceForm extends ConsumerStatefulWidget {
  const _ServiceForm({required this.workspaceId, this.service});

  final String workspaceId;
  final ChurchService? service;

  @override
  ConsumerState<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends ConsumerState<_ServiceForm> {
  late final _s = widget.service;
  late final _title = TextEditingController(text: _s?.title);
  late final _venue = TextEditingController(text: _s?.venue);
  late final _minister = TextEditingController(text: _s?.minister);
  late final _theme = TextEditingController(text: _s?.theme);
  late final _scripture = TextEditingController(text: _s?.scripture);
  late DateTime _date = _s?.date ?? DateUtils.dateOnly(DateTime.now());
  late String _time = _s?.time ?? '';
  Object? _error;

  @override
  void dispose() {
    for (final c in [_title, _venue, _minister, _theme, _scripture]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(churchServicesProvider(widget.workspaceId).notifier)
          .saveService(
            id: _s?.id,
            title: _title.text,
            date: _date,
            time: _time,
            venue: _venue.text,
            minister: _minister.text,
            theme: _theme.text,
            scripture: _scripture.text,
          );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    final locale = context.locale.toString();
    TextField field(TextEditingController c, String label) => TextField(
      controller: c,
      enabled: !busy,
      decoration: InputDecoration(labelText: context.tr(label)),
    );
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_churchError(context, error)),
          ),
        field(_title, 'church.live.service_title'),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => _date = picked);
                      },
                child: Text(DateFormat.yMMMEd(locale).format(_date)),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final parts = _time.split(':');
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: parts.length == 2
                              ? TimeOfDay(
                                  hour: int.tryParse(parts[0]) ?? 9,
                                  minute: int.tryParse(parts[1]) ?? 0,
                                )
                              : const TimeOfDay(hour: 9, minute: 0),
                        );
                        if (picked != null) {
                          setState(
                            () => _time =
                                '${picked.hour.toString().padLeft(2, '0')}:'
                                '${picked.minute.toString().padLeft(2, '0')}',
                          );
                        }
                      },
                child: Text(
                  _time.isEmpty ? context.tr('church.live.pick_time') : _time,
                ),
              ),
            ),
          ],
        ),
        field(_venue, 'church.live.venue'),
        field(_minister, 'church.live.minister'),
        field(_theme, 'church.live.theme'),
        field(_scripture, 'workspaces.fields.scripture'),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}

/// Edits who serves in which role. Each slot is a member or a typed name.
class _RosterForm extends ConsumerStatefulWidget {
  const _RosterForm({required this.workspaceId, required this.service});

  final String workspaceId;
  final ChurchService service;

  @override
  ConsumerState<_RosterForm> createState() => _RosterFormState();
}

class _RosterFormState extends ConsumerState<_RosterForm> {
  late final List<(TextEditingController, String?, TextEditingController)>
  _rows = [
    for (final slot in widget.service.roster)
      (
        TextEditingController(text: slot.role),
        slot.personId,
        TextEditingController(text: slot.name),
      ),
  ];
  Object? _error;

  @override
  void dispose() {
    for (final (role, _, name) in _rows) {
      role.dispose();
      name.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(churchServicesProvider(widget.workspaceId).notifier)
          .setRoster(widget.service.id, [
            for (final (role, person, name) in _rows)
              (role: role.text, personId: person, name: name.text),
          ]);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    final members =
        ref.watch(churchMembersProvider(widget.workspaceId)).value ??
        const <({String id, String name})>[];
    return Column(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_churchError(context, error)),
          ),
        DesignLabel(context.tr('church.live.roster_hint')),
        for (final (i, (role, person, name)) in _rows.indexed)
          KitCard(
            child: Column(
              spacing: 8,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: role,
                        enabled: !busy,
                        decoration: InputDecoration(
                          labelText: context.tr('church.live.role'),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('workspaces.remove'),
                      icon: const Icon(TmsIcons.delete, size: 17),
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              final removed = _rows.removeAt(i);
                              removed.$1.dispose();
                              removed.$3.dispose();
                            }),
                    ),
                  ],
                ),
                DropdownButtonFormField<String?>(
                  initialValue: members.any((m) => m.id == person)
                      ? person
                      : null,
                  decoration: InputDecoration(
                    labelText: context.tr('church.live.member'),
                  ),
                  items: [
                    DropdownMenuItem(
                      child: Text(context.tr('church.live.not_a_member')),
                    ),
                    for (final m in members)
                      DropdownMenuItem(value: m.id, child: Text(m.name)),
                  ],
                  onChanged: busy
                      ? null
                      : (id) => setState(() => _rows[i] = (role, id, name)),
                ),
                if (person == null)
                  TextField(
                    controller: name,
                    enabled: !busy,
                    decoration: InputDecoration(
                      labelText: context.tr('church.live.name'),
                    ),
                  ),
              ],
            ),
          ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => setState(
                  () => _rows.add((
                    TextEditingController(),
                    null,
                    TextEditingController(),
                  )),
                ),
          child: Text(context.tr('church.live.add_role')),
        ),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}
