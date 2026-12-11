import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/church_controller.dart';
import 'church_compose.dart';
import 'church_unit_forms.dart' show churchUnitIcon;

class ChurchUnits extends StatelessWidget {
  const ChurchUnits({
    super.key,
    required this.view,
    this.header,
    this.unitActions,
  });
  final ChurchView view;

  /// Shown above the units, for example an "Add unit" button.
  final Widget? header;

  /// Notice, duty and member tools for a unit the viewer can manage.
  final Widget? Function(WorkspaceRecord unit)? unitActions;
  @override
  Widget build(BuildContext c) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
    children: [
      ?header,
      if (view.units.isEmpty) const SpecialEmpty('units'),
      for (final (i, u) in view.units.indexed)
        Padding(
          key: ValueKey(u.id),
          padding: const EdgeInsets.only(bottom: 10),
          child: DesignEntrance(
            order: i,
            child: KitCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      if (u.fields['icon'] case final icon?)
                        KitTile(
                          churchUnitIcon(icon),
                          color: specialTints[i % specialTints.length],
                          size: 38,
                        )
                      else
                        SpecialInitialTile(
                          u.title.characters.first,
                          specialTints[i % specialTints.length],
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              [
                                (u.fields['when'] ?? '').isEmpty &&
                                        u.fields.containsKey('count')
                                    ? c.tr('church.live.no_meeting')
                                    : u.fields['when'] ?? '',
                                if (u.person.isNotEmpty)
                                  c.tr(
                                    'church.live.led_by',
                                    namedArgs: {'name': u.person},
                                  )
                                else if (u.fields.containsKey('count'))
                                  c.tr('church.live.no_leader'),
                                if (u.fields.containsKey('count'))
                                  c.plural(
                                    'church.live.members_count',
                                    u.field('count'),
                                  ),
                              ].where((part) => part.isNotEmpty).join(' · '),
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      if ((u.fields['me'] ?? '').isNotEmpty)
                        KitStatus(
                          c.tr('church.me.${u.fields['me']}'),
                          KitColor.progress,
                        ),
                    ],
                  ),
                  if (u.notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      u.notes,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                  // Live units list every notice in their tools below.
                  if (unitActions == null &&
                      (u.fields['urgent'] ?? '').isNotEmpty)
                    ChurchUrgent(u.fields['urgent']!),
                  const SizedBox(height: 10),
                  Row(
                    spacing: 10,
                    children: [
                      SpecialFaces([
                        for (final m in (u.fields['members'] ?? '').split('\n'))
                          if (m.trim().isNotEmpty) m.trim(),
                      ]),
                      Expanded(
                        child: Text(
                          unitActions == null ? u.fields['next'] ?? '' : '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ?unitActions?.call(u),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
