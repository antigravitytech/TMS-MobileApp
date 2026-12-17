import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../domain/project_templates.dart';

/// App icons for the web app's template icon names.
IconData templateIcon(String name) => switch (name) {
  'BookOpen' => TmsIcons.book,
  'Cake' => TmsIcons.birthday,
  'CalendarDays' => TmsIcons.calendar,
  'Camera' => TmsIcons.camera,
  'ChefHat' => TmsIcons.chefHat,
  'Church' => TmsIcons.church,
  'Gift' => TmsIcons.gift,
  'Globe' => TmsIcons.globe,
  'GraduationCap' => TmsIcons.school,
  'Handshake' => TmsIcons.handshake,
  'HeartHandshake' => TmsIcons.giving,
  'Lightbulb' => TmsIcons.lightbulb,
  'MapPinned' => TmsIcons.location,
  'Megaphone' => TmsIcons.announcement,
  'Palette' => TmsIcons.palette,
  'PartyPopper' => TmsIcons.celebration,
  'Plane' => TmsIcons.plane,
  'Repeat' => TmsIcons.repeat,
  'Rocket' => TmsIcons.rocket,
  'Scissors' => TmsIcons.scissors,
  'Sparkles' => TmsIcons.sparkles,
  'Star' => TmsIcons.star,
  'Tent' => TmsIcons.tent,
  'Truck' => TmsIcons.truck,
  'Wheat' => TmsIcons.wheat,
  _ => TmsIcons.blankPage,
};

/// A template's name and purpose: a custom one's own words, else the
/// catalog's.
({String name, String purpose}) templateText(
  BuildContext context,
  ProjectTemplate t,
) => t.blank
    ? (
        name: context.tr('projects.wizard.blank'),
        purpose: context.tr('projects.wizard.blank_body'),
      )
    : t.custom
    ? (name: t.name, purpose: t.purpose)
    : (
        name: context.tr('projects.templates.${t.key}.name'),
        purpose: context.tr('projects.templates.${t.key}.purpose'),
      );

const _tones = [
  DesignColor.purple,
  DesignColor.green,
  DesignColor.amber,
  DesignColor.blue,
  DesignColor.red,
  DesignColor.rose,
  DesignColor.teal,
];

/// A template to start from, with what it sets up.
class TemplateCard extends StatelessWidget {
  const TemplateCard({
    super.key,
    required this.template,
    required this.tone,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  /// Deletes a template made in this workspace.
  final VoidCallback? onDelete;
  final ProjectTemplate template;
  final int tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = template;
    final color = _tones[tone % _tones.length];
    final icon = templateIcon(t.icon);
    final (:name, :purpose) = templateText(context, t);
    final duration = DesignMotion.duration(context, DesignMotion.fast);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: duration,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? DesignColor.purple : context.outline,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: DesignColor.purple.withValues(alpha: .25),
                    blurRadius: 24,
                    spreadRadius: -10,
                    offset: const Offset(0, 10),
                  ),
                ]
              : const [],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: .32),
                          color.withValues(alpha: .1),
                        ],
                      ),
                      border: Border.all(color: color.withValues(alpha: .35)),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (!t.blank && t.mode != 'Simple')
                              _Pill(
                                context.tr('project.mode.${t.mode}'),
                                DesignColor.teal,
                              ),
                            if (onDelete case final delete?)
                              KitIconButton(
                                icon: TmsIcons.delete,
                                tooltip: context.tr('project.te.delete'),
                                onPressed: delete,
                              ),
                            AnimatedScale(
                              scale: selected ? 1 : 0,
                              duration: duration,
                              child: const Icon(
                                TmsIcons.checkCircleFilled,
                                color: DesignColor.purple,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          purpose,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.muted,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                        if (!t.blank)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final (key, n) in [
                                  ('d', t.deliverables.length),
                                  ('t', t.taskCount),
                                  ('a', t.automations.length),
                                ])
                                  _Pill(
                                    context.plural(
                                      'projects.wizard.stat_$key',
                                      n,
                                    ),
                                    context.muted,
                                  ),
                              ],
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

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
