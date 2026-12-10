part of 'school_add_sheet.dart';

/// The eight kinds as a 4×2 grid of tiles, each with its icon and colour.
class _KindGrid extends StatelessWidget {
  const _KindGrid({required this.selected, required this.onSelect});
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var row = 0; row < 2; row++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final type in schoolKinds.sublist(row * 4, row * 4 + 4))
                Expanded(
                  child: _KindTile(
                    type: type,
                    selected: type == selected,
                    onTap: () => onSelect(type),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

class _KindTile extends StatelessWidget {
  const _KindTile({
    required this.type,
    required this.selected,
    required this.onTap,
  });
  final String type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = schoolColor(type);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: DesignMotion.fast,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? DesignColor.purple.withValues(alpha: .17)
                : context.panel,
            border: Border.all(
              color: selected ? DesignColor.purple : context.outline,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            spacing: 6,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(schoolIcon(type), size: 16, color: color),
              ),
              Text(
                context.tr('school.type_$type'),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? context.foreground : context.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A wrap of compact chips; the one equal to [selected] is on.
class _Choices extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onTap,
  });
  final List<String> options;
  final String selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final option in options)
        TmsChip(
          compact: true,
          label: option,
          selected: option == selected,
          onTap: () => onTap(option),
        ),
    ],
  );
}

/// People as avatar chips, plus a chip for nobody in particular.
class _People extends StatelessWidget {
  const _People({
    required this.people,
    required this.selected,
    required this.noneLabel,
    required this.onSelect,
  });
  final List<SchoolChild> people;
  final SchoolChild? selected;
  final String noneLabel;
  final ValueChanged<SchoolChild?> onSelect;

  bool _same(SchoolChild a, SchoolChild? b) =>
      b != null && (a.id != null ? a.id == b.id : a.name == b.name);

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final person in people)
        TmsChip(
          label: person.name.split(' ').first,
          selected: _same(person, selected),
          leading: DesignAvatar(
            kitPerson(person.name).$1,
            size: 24,
            color: kitPerson(person.name).$2,
          ),
          onTap: () => onSelect(person),
        ),
      TmsChip(
        label: noneLabel,
        selected: selected == null,
        onTap: () => onSelect(null),
      ),
    ],
  );
}

/// Today, Tomorrow, Next week, or a picked day shown on its own chip.
class _DueChips extends StatelessWidget {
  const _DueChips({
    required this.due,
    required this.today,
    required this.onSelect,
    required this.onPick,
  });
  final DateTime due, today;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final quick = {
      'common.today': today,
      'school.tomorrow': today.add(const Duration(days: 1)),
      'school.next_week': today.add(const Duration(days: 7)),
    };
    final picked = !quick.values.contains(due);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final MapEntry(:key, :value) in quick.entries)
          TmsChip(
            label: context.tr(key),
            selected: due == value,
            onTap: () => onSelect(value),
          ),
        TmsChip(
          label: picked
              ? DateFormat.MMMEd(context.locale.toString()).format(due)
              : context.tr('school.pick_date'),
          icon: TmsIcons.calendar,
          selected: picked,
          onTap: onPick,
        ),
      ],
    );
  }
}
