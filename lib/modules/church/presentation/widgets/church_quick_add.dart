import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add.dart';
import '../../../workspace/presentation/widgets/workspace_quick_add_actions.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/church_controller.dart';
import '../../application/church_services.dart';
import '../../domain/church_service.dart';
import 'church_attendance_sheet.dart';
import 'church_feedback.dart';
import 'church_first_timer_forms.dart';
import 'church_giving_forms.dart';
import 'church_notices.dart';
import 'church_prayer_forms.dart';

/// Live Church quick add, with the prototype's six actions. Recording
/// attendance and giving and adding first-timers are for those who run the
/// church; everyone can share a prayer, post a notice or give an
/// assignment.
class ChurchQuickAdd extends ConsumerWidget {
  const ChurchQuickAdd({super.key, required this.workspaceId});
  final String workspaceId;

  static const _managed = {
    WorkspaceSection.services,
    WorkspaceSection.giving,
    WorkspaceSection.firstTimers,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps the church loaded so the sheets open with its funds and units.
    final church = ref.watch(churchServicesProvider(workspaceId));
    final controllerArgs = (workspaceId, ChurchTab.overview);
    ref.watch(churchControllerProvider(controllerArgs));
    final manage = church.value?.snapshot.canManage == true;
    final actions = ref.read(churchControllerProvider(controllerArgs).notifier);
    return WorkspaceQuickAdd(
      kind: WorkspaceKind.church,
      sections: {
        for (final (_, _, _, section) in quickAddActions(WorkspaceKind.church))
          if (manage || !_managed.contains(section)) section,
      },
      onSection: (section) => switch (section) {
        WorkspaceSection.tasks => TmsRoute.newTask.open(context),
        WorkspaceSection.notices => showChurchNoticeSheet(context, workspaceId),
        WorkspaceSection.prayers => showPrayerSheet(context, actions),
        WorkspaceSection.firstTimers => _withChurch(
          context,
          ref,
          (state) => showFirstTimerSheet(
            context,
            actions,
            units: [for (final u in state.snapshot.units) u.name],
          ),
        ),
        WorkspaceSection.giving => _withChurch(
          context,
          ref,
          (state) => showChurchGiftForm(
            context,
            workspaceId: workspaceId,
            funds: state.snapshot.funds,
          ),
        ),
        WorkspaceSection.services => _withChurch(
          context,
          ref,
          (state) => _recordAttendance(context, ref, state.snapshot.services),
        ),
        _ => section.open(context),
      },
    );
  }

  Future<void> _withChurch(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(ChurchServicesState) open,
  ) async {
    try {
      final state = await ref.read(churchServicesProvider(workspaceId).future);
      if (context.mounted) await open(state);
    } on Exception catch (error) {
      if (context.mounted) {
        designToast(context, churchErrorText(context, error));
      }
    }
  }

  /// Counts today's service, or the latest one before it.
  Future<void> _recordAttendance(
    BuildContext context,
    WidgetRef ref,
    List<ChurchService> services,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final service = services.where((s) => !s.date.isAfter(today)).lastOrNull;
    if (service == null) {
      designToast(context, context.tr('church.live.no_service_to_count'));
      WorkspaceSection.services.open(context);
      return;
    }
    final space = ref.read(churchServicesProvider(workspaceId).notifier);
    await showAttendanceSheet(context, service.toRecord(), (counts) async {
      try {
        await space.recordAttendance(service.id, counts);
        return true;
      } on Exception {
        return false;
      }
    });
  }
}
