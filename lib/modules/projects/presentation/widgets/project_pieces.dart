import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_avatar.dart';

/// Someone's photo, or their initials in their colour.
class PersonFace extends StatelessWidget {
  const PersonFace(this.name, {super.key, this.size = 30, this.photo});
  final String name;
  final double size;
  final String? photo;
  @override
  Widget build(BuildContext context) =>
      TmsAvatar(name: name == '—' ? '' : name, photo: photo, size: size);
}

/// A state in its colour.
class StateChip extends StatelessWidget {
  const StateChip(this.label, this.color, {super.key, this.onTap});
  final String label;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => TmsChip(
    label: label,
    color: color,
    dot: true,
    compact: true,
    onTap: onTap,
  );
}

/// A card with a title, and an action beside it.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    this.title,
    this.action,
    required this.children,
    this.spacing = 10,
  });
  final String? title;
  final Widget? action;
  final List<Widget> children;
  final double spacing;
  @override
  Widget build(BuildContext context) => DesignCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: [
        if (title case final title?)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ...children,
      ],
    ),
  );
}

/// A coloured note with an optional button under it.
class ProjectNote extends StatelessWidget {
  const ProjectNote(
    this.text, {
    super.key,
    this.color = DesignColor.amber,
    this.icon = TmsIcons.warning,
    this.title,
    this.actions = const [],
  });
  final String text;
  final String? title;
  final Color color;
  final IconData icon;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      border: Border.all(color: color.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 10,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 18, color: color),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              if (title case final title?)
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              Text(text, style: const TextStyle(height: 1.4)),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 8, runSpacing: 8, children: actions),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A figure with its name above and a note below.
class ProjectFigure extends StatelessWidget {
  const ProjectFigure(
    this.label,
    this.value, {
    super.key,
    this.note,
    this.color,
    this.progress,
  });
  final String label, value;
  final String? note;
  final Color? color;

  /// Draws a bar between 0 and 1 under the figure.
  final double? progress;
  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, color: context.muted)),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -.3,
            color: color,
          ),
        ),
        if (progress case final value?) ProjectBar(value, color: color),
        if (note case final note?)
          Text(note, style: TextStyle(fontSize: 12, color: context.muted)),
      ],
    ),
  );
}

/// Figures two to a row, the same height.
class FigureGrid extends StatelessWidget {
  const FigureGrid(this.figures, {super.key});
  final List<Widget> figures;
  @override
  Widget build(BuildContext context) => Column(
    spacing: 10,
    children: [
      for (var i = 0; i < figures.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(child: figures[i]),
              if (i + 1 < figures.length) Expanded(child: figures[i + 1]),
            ],
          ),
        ),
    ],
  );
}

class ProjectBar extends StatelessWidget {
  const ProjectBar(this.value, {super.key, this.color});
  final double value;
  final Color? color;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value.clamp(0, 1).toDouble(),
    minHeight: 6,
    color: color ?? DesignColor.purple,
    backgroundColor: context.raised,
    borderRadius: BorderRadius.circular(8),
  );
}

/// A name with its value, side by side or stacked when the value is long.
class ProjectFact extends StatelessWidget {
  const ProjectFact(this.label, this.value, {super.key, this.child, this.note});
  final String label, value;
  final Widget? child;
  final String? note;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      Text(label, style: TextStyle(fontSize: 12.5, color: context.muted)),
      child ??
          Text(value, style: const TextStyle(fontSize: 14.5, height: 1.35)),
      if (note case final note?)
        Text(note, style: TextStyle(fontSize: 12, color: context.muted)),
    ],
  );
}

/// The button that adds to a list, full width below it.
class ProjectAdd extends StatelessWidget {
  const ProjectAdd(this.label, this.onPressed, {super.key, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => DesignButton(
    label,
    icon: icon ?? TmsIcons.add,
    secondary: true,
    onPressed: onPressed,
  );
}
