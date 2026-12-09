part of 'poll_card.dart';

/// An option: its marker, label, and, when results show, its share.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.multiple,
    required this.on,
    required this.share,
    required this.leading,
    required this.onTap,
  });

  final String label;
  final bool multiple, on, leading;
  final double? share;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: onTap != null,
      selected: on,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: on ? DesignColor.purple : context.outline,
                width: on ? 1.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  if (share case final share?)
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: share,
                        child: ColoredBox(
                          color: leading
                              ? DesignColor.purple.withValues(alpha: .2)
                              : context.raised,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          on
                              ? (multiple
                                    ? TmsIcons.checkSquare
                                    : TmsIcons.checkCircle)
                              : (multiple ? TmsIcons.square : TmsIcons.circle),
                          size: 18,
                          color: on ? DesignColor.purple : context.muted,
                        ),
                        Expanded(
                          child: Text(
                            label,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        if (share case final share?)
                          Text(
                            NumberFormat.percentPattern(
                              context.locale.toString(),
                            ).format(share),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
