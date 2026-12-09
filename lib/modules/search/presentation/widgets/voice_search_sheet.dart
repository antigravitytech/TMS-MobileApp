import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/voice_capture/voice_capture_sheet.dart';

Future<void> openVoiceSearch(BuildContext context) async {
  final query = await showVoiceCapture(
    context,
    copy: (
      title: 'search.voice_search',
      prompt: 'search.voice_prompt',
      finishing: 'search.voice_finishing',
      unavailable: 'search.voice_unavailable',
      failed: 'search.voice_failed',
    ),
  );
  if (query != null && context.mounted) {
    context.router.push(NamedRoute<String>(TmsRoute.search.name, args: query));
  }
}
