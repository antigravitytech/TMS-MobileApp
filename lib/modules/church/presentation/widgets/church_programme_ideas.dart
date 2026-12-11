import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../projects/domain/project_templates.dart';
import '../../../projects/presentation/widgets/new_project_template_card.dart'
    show templateIcon;

/// The web's tones for the template cards, in turn.
const _tones = [
  DesignColor.blue,
  DesignColor.amber,
  DesignColor.green,
  DesignColor.purple,
  DesignColor.red,
];

/// "Start a programme": the church templates as cards that open New
/// programme on that template, as at the top of the web's Programmes.
class ChurchProgrammeIdeas extends StatelessWidget {
  const ChurchProgrammeIdeas({super.key, required this.onPick});

  /// Opens New programme on the template with this key.
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.label,
    children: [
      DesignLabel(context.tr('church.programme.ideas')),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final (i, t) in churchTemplates.indexed)
                _IdeaCard(
                  template: t,
                  tone: _tones[i % _tones.length],
                  onTap: () => onPick(t.key),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({
    required this.template,
    required this.tone,
    required this.onTap,
  });
  final ProjectTemplate template;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = context.tr('projects.templates.${template.key}.name');
    return SizedBox(
      width: 168,
      child: Material(
        color: context.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: context.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            button: true,
            label: name,
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      templateIcon(template.icon),
                      color: tone,
                      size: 18,
                    ),
                  ),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    context.tr('projects.templates.${template.key}.purpose'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: context.muted,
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
