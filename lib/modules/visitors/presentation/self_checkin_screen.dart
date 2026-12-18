import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../admin/presentation/widgets/admin_ui.dart';
import '../application/guest_visits_controller.dart';
import '../domain/guest_visit.dart';
import 'front_desk_screen.dart' show deskError;
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/visit_log.dart';
part 'widgets/visit_sheet.dart';
part 'widgets/in_building.dart';

enum _Tab { log, inside }

enum _Range { today, yesterday, week, month }

Color visitStatusColor(VisitStatus s) => switch (s) {
  VisitStatus.inBuilding => DesignColor.green,
  VisitStatus.checkedOut => DesignColor.teal,
  VisitStatus.forceCheckedOut => DesignColor.blue,
  VisitStatus.autoClosed => DesignColor.amber,
  VisitStatus.voided => DesignColor.red,
};

String _time(BuildContext context, DateTime at) =>
    DateFormat.jm(context.locale.toString()).format(at);

/// Guests who checked themselves in with the printed code.
class SelfCheckinScreen extends ConsumerStatefulWidget {
  const SelfCheckinScreen({super.key});
  @override
  ConsumerState<SelfCheckinScreen> createState() => _SelfCheckinScreenState();
}

class _SelfCheckinScreenState extends ConsumerState<SelfCheckinScreen> {
  var _tab = _Tab.log;

  @override
  Widget build(BuildContext context) => DesignPage(
    title: context.tr('visitors.checkin.title'),
    subtitle: context.tr('visitors.checkin.intro'),
    subtitleBelow: true,
    children: [
      KitSegment<_Tab>(
        values: _Tab.values,
        selected: _tab,
        label: (t) => context.tr('visitors.checkin.tabs.${t.name}'),
        onChanged: (t) => setState(() => _tab = t),
      ),
      switch (_tab) {
        _Tab.log => const _VisitLog(),
        _Tab.inside => const _InBuilding(),
      },
    ],
  );
}
