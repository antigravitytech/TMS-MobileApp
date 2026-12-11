import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../application/church_services.dart';
import '../../domain/church_care.dart';
import 'church_feedback.dart';
import 'church_unit_forms.dart';

/// A unit's announcements and duty rota, for everyone. Its leader and
/// managers post and remove them; managers also pick members, edit and
/// remove the unit.
class ChurchUnitTools extends ConsumerWidget {
  const ChurchUnitTools({
    super.key,
    required this.workspaceId,
    required this.unit,
    required this.manage,
    required this.leads,
    required this.busy,
  });

  final String workspaceId;
  final ChurchUnit unit;

  /// [manage]: runs the church. [leads]: leads this unit.
  final bool manage, leads, busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.read(churchServicesProvider(workspaceId).notifier);
    final names = {
      for (final m in churchPickerMembers(ref, workspaceId)) m.id: m.name,
    };
    final locale = context.locale.toString();
    final edit = manage || leads;
    final today = DateUtils.dateOnly(DateTime.now());
    final duties = unit.duties.where((d) => !d.date.isBefore(today));
    final notices = [...unit.notices]
      ..sort((a, b) => (b.urgent ? 1 : 0) - (a.urgent ? 1 : 0));
    Widget remove(String title, Future<void> Function() step) => IconButton(
      tooltip: context.tr('workspaces.remove'),
      visualDensity: VisualDensity.compact,
      icon: const Icon(TmsIcons.close, size: 16),
      onPressed: busy ? null : () => confirmChurchRemove(context, title, step),
    );
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(
        context.tr(key),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: context.muted,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notices.isNotEmpty) ...[
          heading('church.live.announcements'),
          for (final notice in notices)
            Row(
              key: ValueKey(notice.id),
              children: [
                if (notice.urgent)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 6),
                    child: Icon(
                      TmsIcons.warning,
                      size: 15,
                      color: KitColor.overdue,
                    ),
                  ),
                Expanded(
                  child: Text(
                    notice.text,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
                if (edit)
                  remove(
                    notice.text,
                    () => space.removeUnitNotice(unit, notice.id),
                  ),
              ],
            ),
        ],
        heading('church.live.rota'),
        if (duties.isEmpty)
          DesignLabel(context.tr('church.live.no_duties'))
        else
          for (final duty in duties)
            Row(
              key: ValueKey(duty.id),
              children: [
                Expanded(
                  child: Text(
                    [
                      DateFormat.MMMEd(locale).format(duty.date),
                      duty.duty,
                      names[duty.personId] ??
                          context.tr('church.live.unassigned'),
                    ].join(' · '),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                if (edit)
                  remove(duty.duty, () => space.removeDuty(unit, duty.id)),
              ],
            ),
        if (edit) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TmsChip(
                compact: true,
                label: context.tr('church.live.post_notice'),
                icon: TmsIcons.announcement,
                onTap: busy
                    ? null
                    : () => showUnitNoticeForm(context, workspaceId, unit),
              ),
              TmsChip(
                compact: true,
                label: context.tr('church.live.add_duty'),
                icon: TmsIcons.calendar,
                onTap: busy
                    ? null
                    : () => showUnitDutyForm(context, workspaceId, unit),
              ),
              if (manage) ...[
                TmsChip(
                  compact: true,
                  label: context.tr('church.live.unit_members'),
                  icon: TmsIcons.people,
                  onTap: busy
                      ? null
                      : () => showUnitMembersForm(context, workspaceId, unit),
                ),
                TmsChip(
                  compact: true,
                  label: context.tr('church.live.edit_unit'),
                  icon: TmsIcons.edit,
                  onTap: busy
                      ? null
                      : () => showChurchUnitForm(context, workspaceId, unit),
                ),
                TmsChip(
                  compact: true,
                  label: context.tr('church.live.remove_unit'),
                  icon: TmsIcons.delete,
                  color: DesignColor.red,
                  onTap: busy
                      ? null
                      : () => confirmChurchRemove(
                          context,
                          unit.name,
                          () => space.deleteUnit(unit),
                        ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
