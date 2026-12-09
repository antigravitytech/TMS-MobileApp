import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_button.dart';

/// New invoices are made on the web for now. Existing invoices still open
/// and take payments here.
Future<void> showInvoicesOnWeb(BuildContext context) => _showOnWeb(
  context,
  icon: TmsIcons.receipt,
  color: DesignColor.blue,
  copy: 'invoices.on_web',
);

/// New proposals are made on the web for now. Existing proposals still open
/// and move through their stages here.
Future<void> showProposalsOnWeb(BuildContext context) => _showOnWeb(
  context,
  icon: TmsIcons.file,
  color: DesignColor.purple,
  copy: 'individual.proposals_on_web',
);

/// Says that something is created on the web, wherever the app would start
/// it. [copy] holds the `title`, `body` and `ok` keys.
Future<void> _showOnWeb(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String copy,
}) => designSheet<void>(
  context,
  title: '',
  builder: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      Center(child: KitTile(icon, color: color, size: 52)),
      Text(
        sheet.tr('$copy.title'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      Text(
        sheet.tr('$copy.body'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, height: 1.45, color: sheet.muted),
      ),
      const SizedBox(height: DesignSpace.label),
      TmsButton(
        label: sheet.tr('$copy.ok'),
        onPressed: () => Navigator.pop(sheet),
      ),
    ],
  ),
);
