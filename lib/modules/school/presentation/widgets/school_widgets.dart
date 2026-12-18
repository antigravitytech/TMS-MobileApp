import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../data/school_items.dart';
import '../../../../shared/widgets/tms_avatar.dart';

IconData schoolIcon(String type) => switch (type) {
  'hw' => TmsIcons.file,
  'form' => TmsIcons.edit,
  'pta' => TmsIcons.people,
  'buy' => TmsIcons.shoppingCart,
  'test' => TmsIcons.note,
  'event' => TmsIcons.trophy,
  'report' => TmsIcons.report,
  _ => TmsIcons.receipt,
};
Color schoolColor(String type) => switch (type) {
  'hw' => DesignColor.blue,
  'form' => DesignColor.purple,
  'pta' => DesignColor.teal,
  'buy' || 'event' => DesignColor.green,
  'test' => DesignColor.amber,
  'report' => DesignColor.blue,
  _ => DesignColor.red,
};

/// When an item is due: the preview's wording, or a due date with its
/// time for meetings and events.
String schoolWhen(BuildContext c, SchoolItem item) {
  if (item.keyed) return c.tr(item.when);
  final due = item.due;
  if (due == null) return '';
  final day = DateFormat.MMMd(c.locale.toString()).format(due);
  final parts = item.time.split(':').map(int.tryParse).toList();
  if (parts.length != 2 || parts.contains(null)) return day;
  final time = MaterialLocalizations.of(
    c,
  ).formatTimeOfDay(TimeOfDay(hour: parts[0]!, minute: parts[1]!));
  return '$day · $time';
}

/// Where, how much and who checks: the card's extra details.
String schoolExtras(BuildContext c, SchoolItem item) => [
  item.place,
  if (item.amount case final amount?)
    NumberFormat.currency(
      locale: c.locale.toString(),
      symbol: '₦',
      decimalDigits: amount % 1 == 0 ? 0 : 2,
    ).format(amount),
  if (item.checker.isNotEmpty)
    c.tr(
      'school.checked_by',
      namedArgs: {'name': item.checker.split(' ').first},
    ),
].where((s) => s.isNotEmpty).join(' · ');

class SchoolChildChip extends StatelessWidget {
  const SchoolChildChip({
    super.key,
    required this.name,
    required this.initials,
    required this.color,
    required this.selected,
    required this.onTap,
    this.photo,
  });
  final String name, initials;
  final String? photo;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TmsChip(
    label: name,
    selected: selected,
    onTap: onTap,
    leading: TmsAvatar(
      name: name,
      initials: initials,
      photo: photo,
      size: 26,
      color: color,
    ),
  );
}

class SchoolItemCard extends StatelessWidget {
  const SchoolItemCard({
    super.key,
    required this.item,
    required this.onToggle,
    this.photo,
  });
  final SchoolItem item;

  /// The child's profile photo, when they set one.
  final String? photo;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext c) {
    final color = schoolColor(item.type);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(
          color: item.group == 'od' && !item.done
              ? DesignColor.red.withValues(alpha: .45)
              : c.outline,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: .25)),
                ),
                child: Icon(schoolIcon(item.type), size: 19, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${c.tr('school.type_${item.type}')}${item.subject.isNotEmpty ? ' · ${item.keyed ? c.tr(item.subject) : item.subject}' : ''}',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: item.done ? c.muted : c.foreground,
                        decoration: item.done
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (item.child.isNotEmpty) ...[
                          TmsAvatar(name: item.child, photo: photo, size: 26),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            [
                              item.child,
                              schoolWhen(c, item),
                              schoolExtras(c, item),
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 11, color: c.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              KitTick(
                on: item.done,
                label: c.tr('school.toggle', namedArgs: {'title': item.title}),
                onTap: onToggle,
              ),
            ],
          ),
          if (item.note.isNotEmpty && !item.done) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: c.raised,
                border: const Border(
                  left: BorderSide(color: DesignColor.purple, width: 2),
                ),
              ),
              child: Text(
                '“${item.keyed ? c.tr(item.note) : item.note}”',
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks for an optional note to go with "Do it again". Returns null when
/// dismissed, or the note (possibly empty).
Future<String?> askSchoolRedoNote(BuildContext context) {
  final note = TextEditingController();
  return designSheet<String>(
    context,
    title: context.tr('school.again'),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignField(
          label: sheet.tr('school.redo_note_label'),
          hint: sheet.tr('school.redo_note_hint'),
          controller: note,
          lines: 2,
          autofocus: true,
        ),
        DesignButton(
          sheet.tr('school.send_back'),
          onPressed: () => Navigator.pop(sheet, note.text),
        ),
      ],
    ),
  ).whenComplete(note.dispose);
}
