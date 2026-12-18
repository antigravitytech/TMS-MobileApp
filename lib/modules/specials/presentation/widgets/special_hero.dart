import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_avatar.dart';

export 'special_kpi_grid.dart';

/// Text colours on the indigo `.hero`.
const specialLight = Color(0xfff3f5fe);
const specialSoft = Color(0xffc9cbe0);

/// Compact naira, e.g. ₦2.58m or ₦650k.
String specialMoney(BuildContext c, int kobo) => NumberFormat.compactCurrency(
  locale: c.locale.toString(),
  symbol: '₦',
  decimalDigits: kobo >= 100000000 ? 2 : 0,
).format(kobo / 100).toLowerCase();

/// Whole days from [today] until [date].
int daysUntil(DateTime date, DateTime today) =>
    DateTime(date.year, date.month, date.day).difference(today).inDays;

/// A translucent chip on the hero (`.ws-chip` on indigo).
class SpecialHeroChip extends StatelessWidget {
  const SpecialHeroChip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Container(
    height: 26,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x1fffffff),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: .5,
        color: specialLight,
      ),
    ),
  );
}

/// The Overview hero: a big countdown, the event and an intro line. With
/// no [days] (nothing dated ahead) it shows just the event and the intro.
class SpecialCountdownHero extends StatelessWidget {
  const SpecialCountdownHero({
    super.key,
    required this.days,
    required this.chip,
    required this.title,
    required this.line,
    required this.intro,
  });
  final int? days;
  final String chip, title, line, intro;
  @override
  Widget build(BuildContext c) => KitHero(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 14,
          children: [
            if (days case final days?)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$days',
                    style: const TextStyle(
                      fontSize: 56,
                      height: .95,
                      letterSpacing: -2.5,
                      fontWeight: FontWeight.w800,
                      color: specialLight,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.plural('specials.days_to_go', days).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .7,
                      color: specialSoft,
                    ),
                  ),
                ],
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: days == null
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.end,
                children: [
                  SpecialHeroChip(chip),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: days == null ? TextAlign.start : TextAlign.end,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: specialLight,
                    ),
                  ),
                  Text(
                    line,
                    textAlign: days == null ? TextAlign.start : TextAlign.end,
                    style: const TextStyle(fontSize: 12, color: specialSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(intro, style: const TextStyle(fontSize: 13.5, color: specialSoft)),
      ],
    ),
  );
}

/// One Overview card: value, label, icon tint and what tapping does.
/// "N of M sent today's summary" with faces and a Reports button.
class SpecialWorkersCard extends StatelessWidget {
  const SpecialWorkersCard({
    super.key,
    required this.title,
    required this.blockers,
    this.faces,
    this.extra = 3,
  });
  final String title;

  /// The blockers line; hidden when null.
  final String? blockers;

  /// Initials and colours to stack; the demo faces when null.
  final List<(String, Color)>? faces;

  /// How many more people the "+N" bubble counts; none when zero.
  final int extra;
  @override
  Widget build(BuildContext c) {
    final stack = [
      ...faces ?? [('DC', KitColor.avatar(2)), ('CE', KitColor.avatar(4))],
      if (extra > 0) ('+$extra', c.raised),
    ];
    return KitCard(
      child: Row(
        spacing: 12,
        children: [
          if (stack.isNotEmpty)
            SizedBox(
              width: 28 + (stack.length - 1) * 20.0,
              height: 28,
              child: Stack(
                children: [
                  for (final (i, (who, color)) in stack.indexed)
                    Positioned(
                      left: i * 20.0,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: c.panel, width: 2),
                        ),
                        // The last bubble counts the rest.
                        child: who.startsWith('+')
                            ? DesignAvatar(who, size: 28, color: color)
                            : TmsAvatar(initials: who, size: 28, color: color),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (blockers case final blockers?)
                  Text(
                    blockers,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xffee9a6a),
                    ),
                  ),
              ],
            ),
          ),
          KitMiniButton(
            c.tr('specials.reports'),
            onPressed: () => TmsRoute.reports.open(c),
          ),
        ],
      ),
    );
  }
}

/// Money hero: an amount, its target, a ring and three small stats.
class SpecialMoneyHero extends StatelessWidget {
  const SpecialMoneyHero({
    super.key,
    required this.label,
    required this.amount,
    required this.trio,
    this.sub = '',
    this.ratio,
  });
  final String label, amount, sub;

  /// Progress shown in the ring; null hides the ring.
  final double? ratio;
  final List<(String, String)> trio;
  @override
  Widget build(BuildContext c) => KitHero(
    child: Column(
      children: [
        Row(
          spacing: 14,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: specialSoft,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      amount,
                      style: const TextStyle(
                        fontSize: 34,
                        height: 1,
                        letterSpacing: -1.2,
                        fontWeight: FontWeight.w800,
                        color: specialLight,
                      ),
                    ),
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sub,
                      style: const TextStyle(fontSize: 12, color: specialSoft),
                    ),
                  ],
                ],
              ),
            ),
            if (ratio case final r?)
              KitRing(
                value: r,
                label: '${(r * 100).round()}%',
                color: DesignColor.teal,
                track: const Color(0x22ffffff),
                inner: const Color(0xff232532),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          spacing: 8,
          children: [
            for (final (k, v) in trio)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0x10ffffff),
                    border: Border.all(color: const Color(0x14ffffff)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: specialSoft,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          v,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: specialLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
