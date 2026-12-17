part of 'voice_repository.dart';

/// `POST /voice/resolve-destination/{workspace_id}/`. The backend filters
/// the catalog to the workspace's kind, the caller's roles and live pages,
/// and answers `200` with `matched: false` when the AI can't help; only
/// auth and workspace problems are errors.
class LiveVoiceRepository implements VoiceRepository {
  const LiveVoiceRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  @override
  Future<VoiceCommand> resolve(VoiceRequest request) async {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    final body = accountPayload(
      await _network.post<Object?>(
        '/voice/resolve-destination/${Uri.encodeComponent(id)}/',
        data: request.toJson(),
      ),
    );
    if (body is! Map) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return VoiceCommand.fromJson(body.cast<String, dynamic>());
  }
}
