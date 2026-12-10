import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../admin/application/admin_controller.dart';
import '../../../admin/domain/admin.dart';
import '../../domain/attendance_settings.dart';

/// Exempt people, and who else hears about lateness.
class AttendancePeople extends ConsumerWidget {
  const AttendancePeople({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final AttendanceSettings settings;
  final ValueChanged<AttendanceSettings>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String t(String key) => context.tr('attendance.settings.$key');
    final s = settings;
    final members = <WorkspaceMember>[
      for (final m in ref.watch(membersProvider).value ?? const [])
        if (m.status == MemberStatus.active) m,
    ];
    String nameOf(String id) =>
        members.where((m) => m.personId == id).firstOrNull?.name ??
        t('unknown_person');
    final exempt = [
      for (final p in s.exempt)
        p.name.isEmpty ? (id: p.id, name: nameOf(p.id)) : p,
    ];

    Future<void> pick(
      String title,
      Set<String> chosen,
      void Function(List<WorkspaceMember>) apply,
    ) async {
      final picked = await showPeoplePicker(
        context,
        title: title,
        members: members,
        chosen: chosen,
      );
      if (picked != null) apply(picked);
    }

    Widget list(List<AttendancePerson> people, String empty, String listKey) =>
        people.isEmpty
        ? DesignLabel(t(empty))
        : DesignSection(
            children: [
              for (final p in people)
                DesignTile(
                  icon: TmsIcons.person,
                  title: p.name,
                  trailing: onChanged == null
                      ? null
                      : KitIconButton(
                          icon: TmsIcons.delete,
                          tooltip: t('remove'),
                          onPressed: () => onChanged!(
                            listKey == 'exempt'
                                ? s.setExempt([
                                    for (final e in exempt)
                                      if (e.id != p.id) e,
                                  ])
                                : s.setLateness('notify_ids', [
                                    for (final id in s.notifyIds)
                                      if (id != p.id) id,
                                  ]),
                          ),
                        ),
                ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          t('exempt'),
          action: onChanged == null ? null : t('choose'),
          onTap: () =>
              pick(t('exempt'), {for (final p in exempt) p.id}, (picked) {
                onChanged!(
                  s.setExempt([
                    for (final m in picked) (id: m.personId, name: m.name),
                  ]),
                );
              }),
        ),
        DesignLabel(t('exempt_body')),
        list(exempt, 'no_exempt', 'exempt'),
        if (s.latenessAlerts) ...[
          DesignTitle(
            t('notify_people'),
            action: onChanged == null ? null : t('choose'),
            onTap: () =>
                pick(t('notify_people'), s.notifyIds.toSet(), (picked) {
                  onChanged!(
                    s.setLateness('notify_ids', [
                      for (final m in picked) m.personId,
                    ]),
                  );
                }),
          ),
          list(
            [for (final id in s.notifyIds) (id: id, name: nameOf(id))],
            'no_notify',
            'notify',
          ),
        ],
      ],
    );
  }
}

/// Ticks people from the workspace's active members. Returns everyone
/// ticked, or null when cancelled.
Future<List<WorkspaceMember>?> showPeoplePicker(
  BuildContext context, {
  required String title,
  required List<WorkspaceMember> members,
  required Set<String> chosen,
}) {
  final ticked = {...chosen};
  return designSheet<List<WorkspaceMember>>(
    context,
    title: title,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, update) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.field,
        children: [
          if (members.isEmpty)
            DesignLabel(sheet.tr('attendance.settings.no_members'))
          else
            DesignSection(
              children: [
                for (final m in members)
                  CheckboxListTile.adaptive(
                    value: ticked.contains(m.personId),
                    activeColor: DesignColor.purple,
                    title: Text(m.name),
                    subtitle: m.jobTitle.isEmpty
                        ? null
                        : DesignLabel(m.jobTitle),
                    onChanged: (v) => update(
                      () => v == true
                          ? ticked.add(m.personId)
                          : ticked.remove(m.personId),
                    ),
                  ),
              ],
            ),
          DesignButton(
            sheet.tr('attendance.settings.done'),
            onPressed: () => Navigator.pop(sheet, [
              for (final m in members)
                if (ticked.contains(m.personId)) m,
            ]),
          ),
        ],
      ),
    ),
  );
}
