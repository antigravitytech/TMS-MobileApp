part of 'calendar_details.dart';

class _MeetingDetails extends ConsumerStatefulWidget {
  const _MeetingDetails({required this.id});
  final String id;
  @override
  ConsumerState<_MeetingDetails> createState() => _MeetingDetailsState();
}

class _MeetingDetailsState extends ConsumerState<_MeetingDetails> {
  var _busy = false;

  MeetingsController get _meetings => ref.read(meetingsProvider.notifier);

  Future<void> _run(Future<Object?> Function() action, String toast) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) ref.invalidate(meetingDetailProvider(widget.id));
      if (mounted) designToast(context, context.tr(toast));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(Meeting m, {required bool confirm}) async {
    if (confirm &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('calendar.meeting.decline_ask'),
          message: context.tr(
            'calendar.meeting.decline_body',
            namedArgs: {'name': m.organizer},
          ),
          confirmLabel: context.tr('calendar.meeting.decline_after'),
          icon: TmsIcons.close,
        )) {
      return;
    }
    await _run(
      () => _meetings.respond(m, MeetingResponse.declined),
      'calendar.meeting.declined_toast',
    );
  }

  Future<void> _cancel(Meeting m) async {
    if (!await showTmsConfirmDialog(
      context,
      title: context.tr('calendar.meeting.cancel_ask'),
      message: context.tr('calendar.meeting.cancel_body'),
      confirmLabel: context.tr('calendar.meeting.cancel'),
      icon: TmsIcons.delete,
      destructive: true,
    )) {
      return;
    }
    await _run(() => _meetings.cancel(m), 'calendar.meeting.cancelled');
  }

  Future<void> _suggest(Meeting m) async {
    final picked = await showMeetingTimeSheet(
      context,
      title: context.tr('calendar.meeting.suggest_title'),
      start: m.start,
      length: m.end.difference(m.start),
    );
    if (picked == null || !mounted) return;
    await _run(
      () => _meetings.suggest(
        m,
        start: picked.start,
        end: picked.end,
        note: picked.note,
      ),
      'calendar.meeting.suggested',
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(environmentProvider).isLive;
    final detail = live ? ref.watch(meetingDetailProvider(widget.id)) : null;
    if (detail?.error case final error?) {
      return DesignLabel(taskErrorMessage(context, error));
    }
    final m = live
        ? detail?.value
        : ref
              .watch(meetingsProvider)
              .value
              ?.where((m) => m.id == widget.id)
              .firstOrNull;
    final me = ref.watch(calendarPeopleProvider).value?.me;
    if (m == null || me == null) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final mine = m.isOrganizer ?? (m.organizer == me);
    final answer = m.isOrganizer == null ? m.people[me] : m.myResponse;
    final status = m.status;
    final statusColor = switch (status) {
      MeetingStatus.confirmed => DesignColor.green,
      MeetingStatus.pending => DesignColor.amber,
      _ => DesignColor.red,
    };
    final proposal = m.proposal;
    String name(String person) =>
        person == me ? context.tr('calendar.meeting.you') : person;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        _Heading(
          kind: CalendarKind.meeting,
          title: m.title,
          when: calendarWhen(context, m.start, m.end),
          tag: Align(
            alignment: Alignment.centerLeft,
            child: TmsChip(
              label: context.tr('calendar.meeting.status.${status.name}'),
              color: statusColor,
              dot: true,
              compact: true,
            ),
          ),
        ),
        if (proposal != null)
          DesignCard(
            color: Color.alphaBlend(
              DesignColor.amber.withValues(alpha: .12),
              context.panel,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  proposal.by == me
                      ? context.tr(
                          'calendar.meeting.you_proposed',
                          namedArgs: {'name': m.organizer},
                        )
                      : context.tr(
                          'calendar.meeting.proposal_title',
                          namedArgs: {'name': proposal.by},
                        ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                DesignLabel(
                  calendarWhen(context, proposal.start, proposal.end),
                ),
                if (proposal.note.isNotEmpty) DesignLabel('“${proposal.note}”'),
                if (m.canResolve ?? mine)
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: KitMiniButton(
                          context.tr('calendar.meeting.take_it'),
                          primary: true,
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  () => _meetings.resolveProposal(
                                    m,
                                    accept: true,
                                  ),
                                  'calendar.meeting.moved',
                                ),
                        ),
                      ),
                      Expanded(
                        child: KitMiniButton(
                          context.tr('calendar.meeting.keep_original'),
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  () => _meetings.resolveProposal(
                                    m,
                                    accept: false,
                                  ),
                                  'calendar.meeting.kept',
                                ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        CalendarFact(
          TmsIcons.person,
          context.tr('calendar.meeting.organizer'),
          name(m.organizer),
        ),
        if (m.location.isNotEmpty)
          CalendarFact(
            TmsIcons.location,
            context.tr('calendar.meeting.location'),
            m.location,
          ),
        if (m.note.isNotEmpty)
          CalendarFact(
            TmsIcons.note,
            context.tr('calendar.meeting.note'),
            m.note,
          ),
        Text(
          context.tr('calendar.meeting.people'),
          style: TextStyle(fontSize: 12, color: context.muted),
        ),
        DesignSection(
          children: [
            for (final MapEntry(key: person, value: response)
                in m.people.entries)
              DesignTile(
                title: name(person),
                leading: DesignAvatar(
                  kitPerson(person).$1,
                  color: kitPerson(person).$2,
                  size: 34,
                ),
                trailing: Text(
                  context.tr('calendar.meeting.response.${response.name}'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: switch (response) {
                      MeetingResponse.accepted => DesignColor.green,
                      MeetingResponse.declined => DesignColor.red,
                      MeetingResponse.pending => context.muted,
                    },
                  ),
                ),
              ),
          ],
        ),
        if (m.conversationId case final conversation?)
          DesignButton(
            context.tr('calendar.meeting.open_chat'),
            icon: TmsIcons.chat,
            onPressed: () {
              final router = context.router;
              Navigator.pop(context);
              router.pushPath(
                Uri(
                  path: TmsRoute.conversation.path,
                  queryParameters: {
                    'conversation': conversation,
                    'workspace':
                        ref.read(calendarPeopleProvider).value?.scope ?? '',
                  },
                ).toString(),
              );
            },
          ),
        if (m.link.isNotEmpty && !m.cancelled)
          DesignButton(
            context.tr('calendar.meeting.join_call'),
            icon: TmsIcons.monitor,
            onPressed: () => BrowserService.open(Uri.parse(m.link)),
          ),
        if ((m.canRespond ?? (!m.cancelled && !mine)) && answer != null) ...[
          if (answer == MeetingResponse.pending)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: DesignButton(
                    context.tr('calendar.meeting.accept'),
                    busy: _busy,
                    onPressed: () => _run(
                      () => _meetings.respond(m, MeetingResponse.accepted),
                      'calendar.meeting.accepted',
                    ),
                  ),
                ),
                Expanded(
                  child: DesignButton(
                    context.tr('calendar.meeting.decline'),
                    secondary: true,
                    onPressed: _busy ? null : () => _decline(m, confirm: false),
                  ),
                ),
              ],
            )
          else
            DesignTile(
              icon: answer == MeetingResponse.accepted
                  ? TmsIcons.checkCircle
                  : TmsIcons.close,
              color: answer == MeetingResponse.accepted
                  ? DesignColor.green
                  : DesignColor.red,
              title: context.tr(
                answer == MeetingResponse.accepted
                    ? 'calendar.meeting.going'
                    : 'calendar.meeting.not_going',
              ),
              trailing: TextButton(
                onPressed: _busy
                    ? null
                    : answer == MeetingResponse.accepted
                    ? () => _decline(m, confirm: true)
                    : () => _run(
                        () => _meetings.respond(m, MeetingResponse.accepted),
                        'calendar.meeting.accepted',
                      ),
                child: Text(
                  context.tr(
                    answer == MeetingResponse.accepted
                        ? 'calendar.meeting.decline_after'
                        : 'calendar.meeting.change_answer',
                  ),
                ),
              ),
            ),
          if (proposal == null)
            DesignButton(
              context.tr('calendar.meeting.suggest'),
              icon: TmsIcons.editCalendar,
              secondary: true,
              onPressed: _busy ? null : () => _suggest(m),
            ),
        ],
        if (m.canCancel ?? (mine && !m.cancelled))
          TextButton.icon(
            onPressed: _busy ? null : () => _cancel(m),
            style: TextButton.styleFrom(foregroundColor: DesignColor.red),
            icon: const Icon(TmsIcons.delete, size: 18),
            label: Text(context.tr('calendar.meeting.cancel')),
          ),
      ],
    );
  }
}
