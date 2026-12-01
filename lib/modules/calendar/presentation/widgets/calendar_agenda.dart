part of '../calendar_screen.dart';

/// Meetings waiting for my answer, answered in place.
class _Requests extends StatelessWidget {
  const _Requests({
    required this.meetings,
    required this.onOpen,
    required this.onAnswer,
  });
  final List<Meeting> meetings;
  final ValueChanged<Meeting> onOpen;
  final void Function(Meeting, MeetingResponse) onAnswer;
  @override
  Widget build(BuildContext context) => DesignCard(
    color: Color.alphaBlend(
      DesignColor.purple.withValues(alpha: .12),
      context.panel,
    ),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 8,
          children: [
            Icon(TmsIcons.notifications, size: 18, color: context.lavender),
            Expanded(
              child: Text(
                context.plural('calendar.requests.title', meetings.length),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        for (final m in meetings)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onOpen(m),
                child: Row(
                  spacing: 12,
                  children: [
                    DesignAvatar(
                      kitPerson(m.organizer).$1,
                      color: kitPerson(m.organizer).$2,
                      size: 38,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            m.title,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          DesignLabel(calendarWhen(context, m.start, m.end)),
                          DesignLabel(
                            context.tr(
                              'calendar.requests.from',
                              namedArgs: {'name': m.organizer},
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (m.canResolve != true)
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: KitMiniButton(
                        context.tr('calendar.meeting.accept'),
                        primary: true,
                        onPressed: () => onAnswer(m, MeetingResponse.accepted),
                      ),
                    ),
                    Expanded(
                      child: KitMiniButton(
                        context.tr('calendar.meeting.decline'),
                        onPressed: () => onAnswer(m, MeetingResponse.declined),
                      ),
                    ),
                  ],
                ),
            ],
          ),
      ],
    ),
  );
}

/// The selected day's list.
class _Agenda extends StatelessWidget {
  const _Agenda({
    required this.day,
    required this.items,
    required this.loading,
    required this.onAdd,
  });
  final DateTime day;
  final List<CalendarItem> items;
  final bool loading;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                calendarDay(context, day),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (items.isNotEmpty)
              Text(
                context.plural('calendar.items_count', items.length),
                style: TextStyle(fontSize: 13, color: context.muted),
              ),
          ],
        ),
      ),
      if (loading)
        const Padding(
          padding: EdgeInsets.all(28),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (items.isEmpty)
        DesignCard(
          onTap: onAdd,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          child: Column(
            spacing: 4,
            children: [
              Icon(TmsIcons.calendar, color: context.lavender, size: 24),
              const SizedBox(height: 4),
              Text(
                context.tr('calendar.nothing'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              DesignLabel(context.tr('calendar.nothing_hint'), centered: true),
            ],
          ),
        )
      else
        for (final item in items)
          _AgendaRow(
            key: ValueKey(item.id),
            item: item,
            onTap: () => showCalendarDetails(context, item),
          ),
    ],
  );
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({super.key, required this.item, required this.onTap});
  final CalendarItem item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final meeting = item.meeting;
    final cancelled = meeting?.cancelled ?? false;
    final time = item.allDay
        ? context.tr('calendar.all_day')
        : item.end == null
        ? calendarTime(context, item.start)
        : calendarRange(context, item.start, item.end!);
    final detail = [
      if (item.section case final section?)
        context.tr('workspaces.sections.${section.name}.title')
      else
        item.kind.single(context),
      // A routine's detail is a state code, translated here.
      if (item.kind == CalendarKind.routine && item.detail == 'overdue')
        context.tr('calendar.routine_overdue')
      else if (item.detail.isNotEmpty)
        item.detail,
    ].join(' · ');
    return DesignCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: item.kind.color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Row(
                  spacing: 12,
                  children: [
                    CalendarKindBadge(
                      item.kind,
                      size: 38,
                      icon: item.section?.icon,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          Text(
                            switch (item.kind) {
                              CalendarKind.birthday => context.tr(
                                'calendar.birthday_line',
                                namedArgs: {'name': item.title},
                              ),
                              CalendarKind.holiday when item.recordId == null =>
                                item.title.isEmpty
                                    ? context.tr('calendar.holiday')
                                    : context.tr(
                                        'calendar.holidays.${item.title}',
                                      ),
                              _ when item.title.isEmpty => item.kind.single(
                                context,
                              ),
                              _ => item.title,
                            },
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              decoration: cancelled || item.done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
