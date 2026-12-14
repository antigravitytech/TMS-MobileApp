part of 'live_event_vendor_board.dart';

const _categoryIcons = {
  'venue': TmsIcons.home,
  'catering': TmsIcons.catering,
  'decor': TmsIcons.palette,
  'photo': TmsIcons.camera,
  'music': TmsIcons.music,
  'mc': TmsIcons.microphone,
  'cake': TmsIcons.birthday,
  'attire': TmsIcons.attire,
  'beauty': TmsIcons.sparkles,
  'transport': TmsIcons.car,
  'security': TmsIcons.shield,
  'other': TmsIcons.gem,
};

/// The category as a grid of icon tiles, four across; the chosen tile gets a
/// purple tint and outline, as on the web.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 4,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 6,
    crossAxisSpacing: 6,
    childAspectRatio: 1.25,
    children: [
      for (final category in eventVendorCategories)
        _CategoryTile(
          label: context.tr('event.vendor_categories.$category'),
          icon: _categoryIcons[category]!,
          selected: category == selected,
          onTap: onSelect == null ? null : () => onSelect!(category),
        ),
    ],
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.foreground : context.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? DesignColor.purple.withValues(alpha: .14)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? DesignColor.purple : context.outline,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                Icon(icon, size: 18, color: color),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Five tappable stars; tapping the current rating clears it.
class _StarRating extends StatelessWidget {
  const _StarRating({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        children: [
          for (var n = 1; n <= 5; n++)
            IconButton(
              tooltip: context.plural('event.live.vendor_star', n),
              isSelected: n <= value,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 40),
              onPressed: onChanged == null
                  ? null
                  : () => onChanged!(value == n ? 0 : n),
              icon: Icon(
                n <= value ? TmsIcons.starFilled : TmsIcons.star,
                size: 24,
                color: n <= value ? DesignColor.amber : context.muted,
              ),
            ),
        ],
      ),
    ),
  );
}

/// What has been paid so far: the day, the note and the amount.
class _PaymentHistory extends StatelessWidget {
  const _PaymentHistory(this.payments);

  final List<DashboardJson> payments;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat.MMMd(context.locale.toString());
    return TmsFormSection(
      label: context.tr('event.live.vendor_history'),
      child: Container(
        padding: const EdgeInsets.all(DesignSpace.item),
        decoration: BoxDecoration(
          color: context.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          spacing: 6,
          children: [
            for (final payment in payments)
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (DateTime.tryParse('${payment['date']}')
                            case final day?)
                          date.format(day),
                        if (payment['note'] case final String note
                            when note.trim().isNotEmpty)
                          note,
                      ].join(' · '),
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ),
                  Text(
                    _money(context, dashboardKobo(payment['amount'])),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
