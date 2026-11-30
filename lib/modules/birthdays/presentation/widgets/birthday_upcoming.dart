part of '../birthdays_screen.dart';

/// An upcoming birthday: name, days away and a detail line.
typedef _Upcoming = (String name, int daysAway, String subtitle);

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 14),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        color: context.muted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
      ),
    ),
  );
}

String _inTime(BuildContext context, int away) => away < 14
    ? context.plural('birthdays.in_days', away)
    : away < 60
    ? context.plural('birthdays.in_weeks', away ~/ 7)
    : context.plural('birthdays.in_months', (away / 30.4).round());

/// The design's grouped card: date block, name and detail, then how soon.
class _UpcomingList extends StatelessWidget {
  const _UpcomingList({required this.rows, required this.dateOf});

  final List<_Upcoming> rows;
  final DateTime Function(int daysAway) dateOf;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    return DesignCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, (name, away, subtitle)) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: context.outline),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                spacing: 12,
                children: [
                  SizedBox(
                    width: 40,
                    child: Column(
                      children: [
                        Text(
                          DateFormat.MMM(
                            locale,
                          ).format(dateOf(away)).toUpperCase(),
                          style: TextStyle(
                            color: context.lavender,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          DateFormat.d(locale).format(dateOf(away)),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    _inTime(context, away),
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A month with no birthdays, pointing to the next one when there is one.
class _BirthdayEmpty extends StatelessWidget {
  const _BirthdayEmpty({this.next, this.nextDate, this.onNext});

  final String? next;
  final DateTime? nextDate;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: DesignColor.purple.withValues(alpha: .3)),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [DesignColor.purple.withValues(alpha: .16), context.panel],
      ),
    ),
    child: Column(
      spacing: 8,
      children: [
        Container(
          width: 72,
          height: 72,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xffab98f5), Color(0xff6444bf)],
            ),
            boxShadow: [
              BoxShadow(
                color: DesignColor.purple.withValues(alpha: .35),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(TmsIcons.birthday, color: Colors.white, size: 32),
        ),
        Text(
          context.tr('birthdays.nothing_to_celebrate_this_month'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        Text(
          context.tr('birthdays.choose_another_month'),
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted, fontSize: 13),
        ),
        if ((next, nextDate) case (final name?, final date?)) ...[
          const SizedBox(height: 6),
          ActionChip(
            onPressed: onNext,
            avatar: Icon(TmsIcons.calendar, size: 16, color: context.lavender),
            backgroundColor: context.raised,
            side: BorderSide(color: context.outline),
            shape: const StadiumBorder(),
            label: Text(
              context.tr(
                'birthdays.next_up',
                namedArgs: {
                  'name': name,
                  'date': DateFormat.MMMd(
                    context.locale.toString(),
                  ).format(date),
                },
              ),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    ),
  );
}
