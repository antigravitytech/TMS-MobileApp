part of '../self_checkin_screen.dart';

Future<void> showVisitSheet(
  BuildContext context,
  VisitFilter filter,
  String id,
) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _VisitSheet(filter: filter, id: id),
);

/// Asks for an optional note; null when cancelled.
Future<String?> _note(
  BuildContext context, {
  required String title,
  required String body,
  required String button,
  bool destructive = false,
}) {
  final note = TextEditingController();
  return designSheet<String>(
    context,
    title: title,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        DesignLabel(body),
        TmsTextField(
          label: context.tr('visitors.checkin.note'),
          controller: note,
        ),
        DesignButton(
          button,
          color: destructive ? DesignColor.red : null,
          onPressed: () => Navigator.pop(sheet, note.text.trim()),
        ),
      ],
    ),
  ).whenComplete(note.dispose);
}

class _VisitSheet extends ConsumerStatefulWidget {
  const _VisitSheet({required this.filter, required this.id});
  final VisitFilter filter;
  final String id;
  @override
  ConsumerState<_VisitSheet> createState() => _VisitSheetState();
}

class _VisitSheetState extends ConsumerState<_VisitSheet> {
  var _busy = false;

  VisitLogController get _log =>
      ref.read(visitLogProvider(widget.filter).notifier);

  Future<void> _run(
    Future<void> Function() action,
    String toast, {
    bool close = false,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (close) Navigator.pop(context);
      designToast(context, toast);
    } catch (error) {
      if (mounted) designToast(context, deskError(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = ref
        .watch(visitLogProvider(widget.filter))
        .value
        ?.where((v) => v.id == widget.id)
        .firstOrNull;
    final caps = ref.watch(visitCapabilitiesProvider).value;
    if (v == null) return const AdminLoading();
    final named = {'name': v.guest.split(' ').first};
    final when = DateFormat('EEE d MMM · ', context.locale.toString());
    final facts = [
      if (v.reason.isNotEmpty)
        (
          TmsIcons.note,
          'reason',
          [v.reason, if (v.note.isNotEmpty) v.note].join(' · '),
        ),
      if (v.host.isNotEmpty) (TmsIcons.person, 'host', v.host),
      if (v.location.isNotEmpty) (TmsIcons.location, 'location', v.location),
      if (v.phone.isNotEmpty) (TmsIcons.phone, 'phone', v.phone),
      if (v.email.isNotEmpty) (TmsIcons.email, 'email', v.email),
    ];
    final inside = v.status == VisitStatus.inBuilding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          spacing: 14,
          children: [
            DesignAvatar(
              kitPerson(v.guest).$1,
              color: kitPerson(v.guest).$2,
              size: 52,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    v.guest,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  DesignLabel(
                    when.format(v.checkInAt) +
                        (v.checkOutAt == null
                            ? _time(context, v.checkInAt)
                            : context.tr(
                                'visitors.checkin.times',
                                namedArgs: {
                                  'from': _time(context, v.checkInAt),
                                  'to': _time(context, v.checkOutAt!),
                                },
                              )),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TmsChip(
                        label: context.tr(
                          'visitors.checkin.status.${v.status.code}',
                        ),
                        color: visitStatusColor(v.status),
                        dot: true,
                        compact: true,
                      ),
                      if (v.partySize > 1)
                        KitTag(
                          context.plural(
                            'visitors.checkin.group_of',
                            v.partySize,
                          ),
                        ),
                      if (v.flagged)
                        KitTag(context.tr('visitors.checkin.flagged')),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (facts.isNotEmpty)
          DesignSection(
            children: [
              for (final (icon, key, value) in facts)
                DesignTile(
                  icon: icon,
                  title: value,
                  subtitle: context.tr('visitors.checkin.$key'),
                ),
            ],
          ),
        if (inside && caps?.checkout == true)
          DesignButton(
            context.tr('visitors.checkin.check_out'),
            icon: TmsIcons.logout,
            busy: _busy,
            onPressed: () async {
              final note = await _note(
                context,
                title: context.tr(
                  'visitors.checkin.check_out_title',
                  namedArgs: named,
                ),
                body: context.tr(
                  'visitors.checkin.check_out_body',
                  namedArgs: {'time': _time(context, v.checkInAt)},
                ),
                button: context.tr('visitors.checkin.check_out'),
              );
              if (note == null || !context.mounted) return;
              await _run(
                () => _log.checkOut(v, note),
                context.tr('visitors.checkin.checked_out', namedArgs: named),
              );
            },
          ),
        if (caps?.flag == true)
          DesignButton(
            context.tr(
              v.flagged ? 'visitors.checkin.unflag' : 'visitors.checkin.flag',
            ),
            icon: TmsIcons.flag,
            secondary: true,
            onPressed: _busy
                ? null
                : () async {
                    final note = await _note(
                      context,
                      title: context.tr(
                        v.flagged
                            ? 'visitors.checkin.unflag'
                            : 'visitors.checkin.flag',
                      ),
                      body: context.tr('visitors.checkin.flag_body'),
                      button: context.tr(
                        v.flagged
                            ? 'visitors.checkin.unflag'
                            : 'visitors.checkin.flag',
                      ),
                    );
                    if (note == null || !context.mounted) return;
                    await _run(
                      () => _log.flag(v, !v.flagged, note),
                      context.tr(
                        v.flagged
                            ? 'visitors.checkin.unflagged_toast'
                            : 'visitors.checkin.flagged_toast',
                      ),
                    );
                  },
          ),
        if (caps?.voidVisit == true && v.status != VisitStatus.voided)
          TextButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final note = await _note(
                      context,
                      title: context.tr('visitors.checkin.void'),
                      body: context.tr('visitors.checkin.void_body'),
                      button: context.tr('visitors.checkin.void'),
                      destructive: true,
                    );
                    if (note == null || !context.mounted) return;
                    await _run(
                      () => _log.voidVisit(v, note),
                      context.tr('visitors.checkin.voided'),
                    );
                  },
            style: TextButton.styleFrom(foregroundColor: DesignColor.amber),
            icon: const Icon(TmsIcons.removeCircle, size: 18),
            label: Text(context.tr('visitors.checkin.void')),
          ),
        if (caps?.delete == true)
          TextButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    if (!await showTmsConfirmDialog(
                      context,
                      title: context.tr(
                        'visitors.checkin.delete_title',
                        namedArgs: named,
                      ),
                      message: context.tr('visitors.checkin.delete_body'),
                      confirmLabel: context.tr('visitors.checkin.delete'),
                      icon: TmsIcons.delete,
                      destructive: true,
                    )) {
                      return;
                    }
                    if (!context.mounted) return;
                    await _run(
                      () => _log.delete(v),
                      context.tr('visitors.checkin.deleted'),
                      close: true,
                    );
                  },
            style: TextButton.styleFrom(foregroundColor: DesignColor.red),
            icon: const Icon(TmsIcons.delete, size: 18),
            label: Text(context.tr('visitors.checkin.delete')),
          ),
      ],
    );
  }
}
