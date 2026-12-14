import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_icon_action.dart';
import '../../../../shared/widgets/tms_search_field.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../domain/club_attendance_mark.dart';

/// Live attendance, as in the prototype with the web's search and remove:
/// how many are present, maybe or absent, then each member with their
/// position and session and a Present / Maybe / Absent switch.
class LiveClubAttendance extends StatefulWidget {
  const LiveClubAttendance({
    super.key,
    required this.attendance,
    required this.busy,
    required this.onMark,
    required this.onAdd,
    required this.onRemove,
  });

  final List<WorkspaceRecord> attendance;
  final bool busy;
  final void Function(WorkspaceRecord, ClubAttendanceMark) onMark;
  final VoidCallback onAdd;
  final ValueChanged<WorkspaceRecord> onRemove;

  @override
  State<LiveClubAttendance> createState() => _LiveClubAttendanceState();
}

class _LiveClubAttendanceState extends State<LiveClubAttendance> {
  static const _tones = [KitColor.done, KitColor.submitted, KitColor.overdue];
  var _query = '';

  @override
  Widget build(BuildContext c) {
    final number = NumberFormat.decimalPattern(c.locale.toString());
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final a in widget.attendance)
        if (query.isEmpty ||
            '${a.title} ${a.notes} ${a.group}'.toLowerCase().contains(query))
          a,
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        specialIntro(c, 'club.attendance_intro'),
        DesignEntrance(
          child: Row(
            spacing: 8,
            children: [
              for (final mark in ClubAttendanceMark.values)
                Expanded(
                  child: KitCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          number.format(
                            widget.attendance
                                .where((a) => a.status == mark.status)
                                .length,
                          ),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _tones[mark.index],
                          ),
                        ),
                        Text(
                          c.tr('club.marks.${mark.name}'),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DesignSpace.item),
        if (widget.attendance.length > 4) ...[
          TmsSearchField(
            hint: c.tr('club.form.search'),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: DesignSpace.item),
        ],
        if (widget.attendance.isEmpty)
          const SpecialEmpty(
            'attendance',
            detailKey: 'club.live.attendance_empty',
          )
        else if (shown.isEmpty)
          Text(
            c.tr('club.form.no_match'),
            style: TextStyle(fontSize: 13, color: c.muted),
          )
        else
          DesignEntrance(
            order: 1,
            child: KitList(
              children: [
                for (final a in shown)
                  _AttendeeRow(
                    key: ValueKey(a.id),
                    attendee: a,
                    busy: widget.busy,
                    onMark: (mark) => widget.onMark(a, mark),
                    onRemove: () => widget.onRemove(a),
                  ),
              ],
            ),
          ),
        const SizedBox(height: DesignSpace.item),
        DesignButton(
          c.tr('club.add_member'),
          secondary: true,
          onPressed: widget.busy ? null : widget.onAdd,
        ),
      ],
    );
  }
}

class _AttendeeRow extends StatelessWidget {
  const _AttendeeRow({
    super.key,
    required this.attendee,
    required this.busy,
    required this.onMark,
    required this.onRemove,
  });

  final WorkspaceRecord attendee;
  final bool busy;
  final ValueChanged<ClubAttendanceMark> onMark;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext c) {
    final a = attendee;
    final person = kitPerson(a.title);
    final meta = [a.notes, a.group].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
      child: Column(
        children: [
          Row(
            spacing: 12,
            children: [
              DesignAvatar(person.$1, size: 38, color: person.$2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                  ],
                ),
              ),
              TmsIconAction(
                icon: TmsIcons.delete,
                tooltip: c.tr('workspaces.remove'),
                onTap: busy ? null : onRemove,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: KitSegment<ClubAttendanceMark>(
              values: ClubAttendanceMark.values,
              selected: ClubAttendanceMark.fromStatus(a.status),
              label: (mark) => c.tr('club.marks.${mark.name}'),
              onChanged: busy ? null : onMark,
            ),
          ),
        ],
      ),
    );
  }
}
