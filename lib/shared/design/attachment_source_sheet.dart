import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/media_service.dart';
import 'design_widgets.dart';
import 'tms_icons.dart';

/// On iOS choose between the system photo library and document browser.
Future<AttachmentSource?> chooseAttachmentSource(
  BuildContext context, {
  required String title,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    return AttachmentSource.files;
  }
  return designSheet<AttachmentSource>(
    context,
    title: title,
    builder: (sheet) => Column(
      children: [
        DesignTile(
          title: sheet.tr('files.photos'),
          icon: TmsIcons.gallery,
          onTap: () => Navigator.pop(sheet, AttachmentSource.photos),
        ),
        DesignTile(
          title: sheet.tr('common.files'),
          icon: TmsIcons.folderOpen,
          onTap: () => Navigator.pop(sheet, AttachmentSource.files),
        ),
      ],
    ),
  );
}
