import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../domain/voice_catalog.dart';
import '../domain/voice_command.dart';
import '../domain/voice_match.dart';

part 'live_voice_repository.dart';
part 'mock_voice_repository.dart';

/// The bundled catalog the backend also works from.
const voiceCatalogAsset = 'assets/voice/voice_destinations.json';

/// The app's copy of the voice catalog, read once.
final voiceCatalogProvider = FutureProvider<VoiceCatalog>(
  (_) async => VoiceCatalog.fromJson(
    jsonDecode(await rootBundle.loadString(voiceCatalogAsset))
        as Map<String, dynamic>,
  ),
);

final voiceRepositoryProvider = Provider<VoiceRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveVoiceRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockVoiceRepository(
    () => ref.read(voiceCatalogProvider.future),
    kind: ref.watch(activeWorkspaceKindProvider)?.name,
  );
});

abstract interface class VoiceRepository {
  /// The destination for what the person said. A request nothing fits comes
  /// back with `matched: false`, not as a failure.
  Future<VoiceCommand> resolve(VoiceRequest request);
}
