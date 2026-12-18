import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../data/school_items.dart';
import '../../../../shared/widgets/tms_avatar.dart';

class SchoolReview extends StatelessWidget {
  const SchoolReview({
    super.key,
    required this.item,
    required this.onApprove,
    required this.onRedo,
    this.photo,
  });

  /// The child's profile photo, when they set one.
  final String? photo;

  /// The done work to check. The preview's worksheet carries translation
  /// keys and its written answers; live work shows its own details.
  final SchoolItem item;
  final VoidCallback onApprove, onRedo;
  @override
  Widget build(BuildContext c) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: DesignColor.purple.withValues(alpha: .17),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: DesignColor.purple),
    ),
    child: Column(
      children: [
        Row(
          children: [
            TmsAvatar(
              name: item.child,
              photo: photo,
              color: DesignColor.amber,
              size: 34,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.keyed ? c.tr(item.title) : item.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.keyed
                        ? c.tr(item.when)
                        : [
                            item.child,
                            item.subject,
                            item.note,
                          ].where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (item.keyed) ...[
          const SizedBox(height: 12),
          Container(
            height: 110,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xfff3efdf),
              borderRadius: BorderRadius.circular(14),
            ),
            child: CustomPaint(
              painter: _Paper(),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '½ + ¼ = ¾\n⅔ − ⅙ = ½\n3 × ⅓ = 1',
                  style: const TextStyle(
                    color: Color(0xff263d71),
                    fontFamily: 'Inter',
                    fontStyle: FontStyle.italic,
                    fontSize: 13,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onRedo,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  foregroundColor: const Color(0xfff59562),
                  side: const BorderSide(color: Color(0xff986a50)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  c.tr('school.again'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: onApprove,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  backgroundColor: DesignColor.green,
                  foregroundColor: DesignColor.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(TmsIcons.check, size: 15),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        c.tr('school.looks_good'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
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

class _Paper extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xffd4d4c4)
      ..strokeWidth = .5;
    for (double y = 20; y < s.height; y += 18) {
      c.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Paper old) => false;
}
