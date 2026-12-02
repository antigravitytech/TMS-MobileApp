part of '../live_event_screen.dart';

/// The event's details, RSVP totals and an Edit button.
class _EventDetails extends StatelessWidget {
  const _EventDetails({
    required this.workspaceId,
    required this.event,
    required this.view,
    required this.busy,
  });

  final String workspaceId;
  final DashboardJson event;
  final EventView view;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final date = dashboardDate(event['date']);
    final deadline = dashboardDate(event['rsvp_deadline']);
    final budget = dashboardKobo(event['budget']);
    String text(String key) => dashboardText(event[key]);
    final rows = <(String, String)>[
      ('event.live.hosts', text('hosts')),
      (
        'event.live.when',
        [
          if (date != null) DateFormat.yMMMMEEEEd(locale).format(date),
          text('start_time'),
        ].where((part) => part.isNotEmpty).join(' · '),
      ),
      (
        'event.live.where',
        [
          text('venue'),
          text('address'),
        ].where((part) => part.isNotEmpty).join(', '),
      ),
      ('event.live.dress_code', text('dress_code')),
      (
        'workspaces.capacity',
        dashboardInteger(event['capacity']) == 0
            ? ''
            : '${dashboardInteger(event['capacity'])}',
      ),
      ('event.budget', budget == 0 ? '' : naira(context, budget)),
      (
        'event.live.rsvp_by',
        deadline == null ? '' : DateFormat.yMMMd(locale).format(deadline),
      ),
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        KitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                text('name'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (final (label, value) in rows)
                if (value.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      text: '${context.tr(label)}: ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      children: [
                        TextSpan(
                          text: value,
                          style: const TextStyle(fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
              if (text('description') case final about when about.isNotEmpty)
                DesignLabel(about),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DesignLabel(
          context.tr('event.awaiting', namedArgs: {'n': '${view.awaiting}'}),
        ),
        DesignLabel(
          '${context.tr('event.seats_confirmed')}: ${view.seatsConfirmed}',
        ),
        const SizedBox(height: 16),
        DesignButton(
          context.tr('event.live.edit_details'),
          onPressed: busy
              ? null
              : () => designSheet<void>(
                  context,
                  title: context.tr('event.live.edit_details'),
                  builder: (_) =>
                      _DetailsForm(workspaceId: workspaceId, event: event),
                ),
        ),
      ],
    );
  }
}

/// Edits the event's name, hosts, day, time, place, capacity and budget.
class _DetailsForm extends ConsumerStatefulWidget {
  const _DetailsForm({required this.workspaceId, required this.event});
  final String workspaceId;
  final DashboardJson event;
  @override
  ConsumerState<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<_DetailsForm> {
  late final _e = widget.event;
  late final _fields = {
    for (final key in [
      'name',
      'hosts',
      'start_time',
      'venue',
      'address',
      'dress_code',
      'description',
    ])
      key: TextEditingController(text: dashboardText(_e[key])),
    'capacity': TextEditingController(
      text: dashboardInteger(_e['capacity']) == 0
          ? ''
          : '${dashboardInteger(_e['capacity'])}',
    ),
    'budget': TextEditingController(
      text: switch (dashboardKobo(_e['budget'])) {
        0 => '',
        final kobo => (kobo / 100).toStringAsFixed(kobo % 100 == 0 ? 0 : 2),
      },
    ),
  };
  late DateTime? _date = dashboardDate(_e['date']);
  late DateTime? _deadline = dashboardDate(_e['rsvp_deadline']);
  Object? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    String v(String key) => _fields[key]!.text;
    try {
      await ref
          .read(eventSpaceProvider(widget.workspaceId).notifier)
          .updateDetails(
            name: v('name'),
            hosts: v('hosts'),
            date: _date,
            startTime: v('start_time'),
            venue: v('venue'),
            address: v('address'),
            dressCode: v('dress_code'),
            capacity: v('capacity'),
            budget: v('budget'),
            rsvpDeadline: _deadline,
            description: v('description'),
          );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<DateTime?> _pick(DateTime? current) => showDatePicker(
    context: context,
    initialDate: current ?? DateUtils.dateOnly(DateTime.now()),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(eventSpaceProvider(widget.workspaceId)).value?.saving == true;
    final locale = context.locale.toString();
    Widget field(String key, String label, [TextInputType? keyboard]) =>
        TextField(
          controller: _fields[key],
          enabled: !busy,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: context.tr(label)),
        );
    Widget day(String label, DateTime? value, ValueChanged<DateTime> set) =>
        OutlinedButton(
          onPressed: busy
              ? null
              : () async {
                  final picked = await _pick(value);
                  if (picked != null) setState(() => set(picked));
                },
          child: Text(
            value == null
                ? context.tr(label)
                : '${context.tr(label)}: '
                      '${DateFormat.yMMMd(locale).format(value)}',
          ),
        );
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_eventError(context, error)),
          ),
        field('name', 'workspaces.event_name'),
        field('hosts', 'event.live.hosts'),
        day('event.live.date', _date, (d) => _date = d),
        field('start_time', 'event.live.start_time'),
        field('venue', 'workspaces.venue'),
        field('address', 'event.live.address'),
        field('dress_code', 'event.live.dress_code'),
        field('capacity', 'workspaces.capacity', TextInputType.number),
        field(
          'budget',
          'workspaces.budget_ngn',
          const TextInputType.numberWithOptions(decimal: true),
        ),
        day('event.live.rsvp_by', _deadline, (d) => _deadline = d),
        field('description', 'event.live.about'),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}

/// A guest's reply, invitation and removal.
Future<void> _showGuestSheet(
  BuildContext context,
  String workspaceId,
  WorkspaceRecord guest,
) => designSheet<void>(
  context,
  title: guest.title,
  builder: (sheet) => Consumer(
    builder: (context, ref, _) {
      final space = ref.read(eventSpaceProvider(workspaceId).notifier);
      Future<void> run(Future<void> Function() step) async {
        try {
          await step();
          if (sheet.mounted) Navigator.pop(sheet);
        } on Exception catch (error) {
          if (context.mounted) {
            designToast(context, _eventError(context, error));
          }
        }
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          DesignLabel(context.tr('event.live.set_reply')),
          for (final (rsvp, label) in [
            ('attending', 'event.rsvp.confirmed'),
            ('maybe', 'event.rsvp.maybe'),
            ('declined', 'event.rsvp.declined'),
            ('invited', 'event.rsvp.pending'),
          ])
            OutlinedButton(
              onPressed: () => run(() => space.setRsvp(guest, rsvp)),
              child: Text(context.tr(label)),
            ),
          if (guest.status == WorkspaceStatus.notInvited)
            FilledButton(
              onPressed: () => run(() => space.invite(guest)),
              child: Text(context.tr('event.live.mark_invited')),
            ),
          TextButton(
            onPressed: () => run(() => space.removeGuest(guest)),
            child: Text(context.tr('workspaces.remove')),
          ),
        ],
      );
    },
  ),
);
