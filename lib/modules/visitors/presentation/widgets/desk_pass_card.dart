part of '../front_desk_screen.dart';

Color _statusColor(String status) => switch (status) {
  'expected' => DesignColor.teal,
  'waiting' || 'hold_over' => DesignColor.amber,
  'admitted' || 'inside' => DesignColor.green,
  'on_hold' => DesignColor.blue,
  'declined' || 'cancelled' || 'expired' => DesignColor.red,
  _ => DesignColor.purple,
};

/// The desk steps for a pass in [status]; the first is the main one.
List<PassAction> _deskActions(String status) => switch (status) {
  'expected' => [PassAction.arrive, PassAction.cancel],
  'waiting' || 'on_hold' || 'hold_over' => [PassAction.ping],
  'admitted' => [PassAction.inside],
  'declined' || 'inside' => [PassAction.leave],
  _ => const [],
};

class _DeskPassCard extends ConsumerStatefulWidget {
  const _DeskPassCard({super.key, required this.id, this.sheet = false});
  final String id;

  /// Shown in a sheet after finding a code, without the card frame.
  final bool sheet;
  @override
  ConsumerState<_DeskPassCard> createState() => _DeskPassCardState();
}

class _DeskPassCardState extends ConsumerState<_DeskPassCard> {
  PassAction? _busy;

  Future<void> _act(VisitPass pass, PassAction action) async {
    setState(() => _busy = action);
    final toast = context.tr(
      'visitors.desk.done.${action.action}',
      namedArgs: {
        'name': pass.guest.split(' ').first,
        'host': pass.host.isEmpty
            ? context.tr('visitors.desk.the_host')
            : pass.host.split(' ').first,
      },
    );
    try {
      await ref.read(frontDeskProvider.notifier).act(pass, action);
      if (mounted) designToast(context, toast);
    } catch (error) {
      if (mounted) designToast(context, deskError(context, error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pass = ref
        .watch(frontDeskProvider)
        .value
        ?.where((p) => p.id == widget.id)
        .firstOrNull;
    if (pass == null) return const SizedBox.shrink();
    final face = kitPerson(pass.guest);
    final color = _statusColor(pass.status);
    final actions = _deskActions(pass.status);
    final where = [
      if (pass.desk.isNotEmpty) pass.desk,
      if (pass.host.isNotEmpty) pass.host,
    ].join(' · ');
    final details = [
      if (where.isNotEmpty) where,
      if (pass.purpose.isNotEmpty) pass.purpose,
      if (pass.partySize > 1)
        context.plural('visitors.desk.party_line', pass.partySize),
      if (pass.arrivedAt case final at?)
        context.tr(
          'visitors.desk.arrived_at',
          namedArgs: {
            'time': DateFormat.jm(context.locale.toString()).format(at),
          },
        ),
    ];
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 12,
          children: [
            DesignAvatar(face.$1, color: face.$2, size: widget.sheet ? 48 : 40),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    pass.guest,
                    style: TextStyle(
                      fontSize: widget.sheet ? 19 : 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  KitTag(pass.code),
                ],
              ),
            ),
            TmsChip(
              label: context.tr('visitors.desk.status.${pass.status}'),
              color: color,
              dot: true,
              compact: true,
            ),
          ],
        ),
        for (final line in details) DesignLabel(line),
        if (pass.status == 'waiting')
          Text(
            context.tr(
              'visitors.desk.waiting_for',
              namedArgs: {
                'who': pass.host.isEmpty
                    ? context.tr('visitors.desk.the_host')
                    : pass.host.split(' ').first,
              },
            ),
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: context.lavender,
            ),
          ),
        if (actions.isNotEmpty)
          Row(
            spacing: 8,
            children: [
              for (final (i, action) in actions.indexed)
                Expanded(
                  child: _busy == action
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        )
                      : KitMiniButton(
                          context.tr('visitors.desk.action.${action.action}'),
                          primary: i == 0 && action != PassAction.ping,
                          onPressed: _busy != null
                              ? null
                              : () => _act(pass, action),
                        ),
                ),
            ],
          ),
      ],
    );
    return widget.sheet ? body : DesignCard(child: body);
  }
}
