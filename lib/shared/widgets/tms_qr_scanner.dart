import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../design/design_widgets.dart';

/// The scanner widget owns the camera lifecycle while the sheet is visible.
Future<String?> scanGuestCode(BuildContext context) {
  var completed = false;
  return designSheet<String>(
    context,
    title: context.tr('visitors.public.scan'),
    builder: (sheet) => AspectRatio(
      aspectRatio: 1,
      child: MobileScanner(
        errorBuilder: (_, _) => Center(
          child: DesignLabel(sheet.tr('visitors.public.camera_error')),
        ),
        onDetect: (capture) {
          if (completed) return;
          final code = capture.barcodes
              .where((b) => b.format == BarcodeFormat.qrCode)
              .firstOrNull
              ?.rawValue;
          if (code == null || code.trim().isEmpty) return;
          completed = true;
          Navigator.pop(sheet, code);
        },
      ),
    ),
  );
}
