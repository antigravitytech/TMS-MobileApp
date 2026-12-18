import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/kit/dated_row.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/church_controller.dart';
import 'church_attendance_sheet.dart';
import '../../../../shared/widgets/tms_avatar.dart';

part 'church_service_cards.dart';

class ChurchServices extends StatelessWidget {
  const ChurchServices({
    super.key,
    required this.view,
    this.actions,
    this.saveAttendance,
    this.header,
    this.serviceActions,
    this.canCount = true,
  });
  final ChurchView view;

  /// Preview changes; live screens pass [saveAttendance] instead.
  final ChurchController? actions;
  final Future<bool> Function(WorkspaceRecord, Map<String, int>)?
  saveAttendance;

  /// Shown above the list, for example an "Add service" button.
  final Widget? header;

  /// Edit, roster and delete buttons for a service, when the user manages.
  final Widget Function(WorkspaceRecord service)? serviceActions;

  /// Whether the viewer records attendance.
  final bool canCount;

  Future<void> _count(BuildContext c, WorkspaceRecord service) =>
      showAttendanceSheet(
        c,
        service,
        (counts) =>
            saveAttendance?.call(service, counts) ??
            actions?.saveAttendance(service, counts) ??
            Future.value(false),
      );
  @override
  Widget build(BuildContext c) {
    final next = view.nextService;
    final locale = c.locale.toString();
    final serve = [
      for (final line in (next?.fields['serve'] ?? '').split('\n'))
        if (line.contains('|')) line.split('|'),
    ];
    final isToday = next != null && DateUtils.isSameDay(next.date, view.today);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        ?header,
        if (view.services.isEmpty) const SpecialEmpty('services'),
        if (next != null)
          DesignEntrance(
            child: KitHero(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SpecialHeroChip(
                    c.tr(
                      'church.next_service',
                      namedArgs: {
                        'when': isToday
                            ? c.tr('common.today')
                            : DateFormat.MMMEd(locale).format(next.date!),
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    next.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: specialLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      DateFormat.EEEE(locale).format(next.date!),
                      DateFormat.jm(locale).format(next.date!),
                      if (next.group.isNotEmpty) next.group,
                      if (next.person.isNotEmpty) next.person,
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: specialSoft),
                  ),
                  if (next.notes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      next.notes,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontStyle: FontStyle.italic,
                        color: specialLight,
                      ),
                    ),
                  ],
                  if (isToday && canCount) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: FilledButton(
                        onPressed: () => _count(c, next),
                        style: FilledButton.styleFrom(
                          backgroundColor: specialLight,
                          foregroundColor: DesignColor.ink,
                          textStyle: Theme.of(c).textTheme.labelLarge,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        child: Text(c.tr('church.record_attendance')),
                      ),
                    ),
                  ],
                  if (serviceActions case final build?)
                    Theme(
                      data: Theme.of(c).copyWith(
                        iconTheme: const IconThemeData(color: specialLight),
                      ),
                      child: build(next),
                    ),
                ],
              ),
            ),
          ),
        if (serve.isNotEmpty) ...[
          const SizedBox(height: 12),
          ChurchServingCard(serve),
        ],
        if (view.trend.isNotEmpty) ...[
          const SizedBox(height: 12),
          ChurchTrendCard(view),
        ],
        if (view.past.isNotEmpty)
          ChurchPastServices(
            view: view,
            onCount: canCount ? (record) => _count(c, record) : null,
          ),
        if (view.upcoming.length > 1) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
            child: Text(
              c.tr('church.coming_up').toUpperCase(),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
                color: c.muted,
              ),
            ),
          ),
          KitList(
            children: [
              for (final s in view.upcoming.skip(1))
                DatedRow(
                  key: ValueKey(s.id),
                  date: s.date!,
                  title: s.title,
                  meta: [
                    DateFormat.jm(locale).format(s.date!),
                    if (s.notes.isNotEmpty) s.notes,
                  ].join(' · '),
                  trailing: serviceActions?.call(s),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
