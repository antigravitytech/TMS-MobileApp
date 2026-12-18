import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/kit/qr_painter.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../admin/application/admin_controller.dart';
import '../../admin/presentation/widgets/admin_ui.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/guest_visits_controller.dart';
import '../application/visitor_setup_controller.dart';
import '../domain/guest_visit.dart';
import '../domain/visitor_setup.dart';
import 'front_desk_screen.dart' show deskError;
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/setup_desks.dart';
part 'widgets/setup_qr.dart';
part 'widgets/setup_settings.dart';
part 'widgets/setup_access_audit.dart';
part 'widgets/setup_limits.dart';
part 'widgets/setup_locations.dart';

enum _Tab { desks, qr, settings, audit }

/// What the desk list is called in this kind of workspace.
String desksTitle(BuildContext context, WorkspaceKind kind) => context.tr(
  'visitors.setup.desks_title.${switch (kind) {
    WorkspaceKind.business || WorkspaceKind.estate || WorkspaceKind.church || WorkspaceKind.family || WorkspaceKind.event || WorkspaceKind.individual => kind.name,
    _ => 'other',
  }}',
);

/// Desks, the self check-in code, the guest page and the audit log.
class VisitorSetupScreen extends ConsumerStatefulWidget {
  const VisitorSetupScreen({super.key});
  @override
  ConsumerState<VisitorSetupScreen> createState() => _VisitorSetupScreenState();
}

class _VisitorSetupScreenState extends ConsumerState<VisitorSetupScreen> {
  var _tab = _Tab.desks;

  @override
  Widget build(BuildContext context) {
    final kind = ref.watch(adminKindProvider);
    return DesignPage(
      title: context.tr('visitors.setup.title'),
      children: [
        KitSegment<_Tab>(
          values: _Tab.values,
          selected: _tab,
          label: (t) => context.tr('visitors.setup.tabs.${t.name}'),
          onChanged: (t) => setState(() => _tab = t),
        ),
        switch (_tab) {
          _Tab.desks => _Desks(title: desksTitle(context, kind)),
          _Tab.qr => const _Qr(),
          _Tab.settings => const _Settings(),
          _Tab.audit => const _Audit(),
        },
      ],
    );
  }
}

/// Shows a failed request: refusals in the server's words.
void _setupError(BuildContext context, Object error) =>
    designToast(context, deskError(context, error));
