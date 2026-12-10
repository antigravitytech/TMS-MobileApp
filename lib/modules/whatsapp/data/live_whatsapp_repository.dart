part of 'whatsapp_repository.dart';

typedef _Json = Map<String, dynamic>;

class LiveWhatsAppRepository implements WhatsAppRepository {
  const LiveWhatsAppRepository(this._network);

  final NetworkCallsRepository _network;

  @override
  Future<WhatsAppLink?> link() async {
    final response = await _network.get<Object?>('/whatsapp/get-link/');
    // `null` is a valid answer: no number is linked.
    if (response.isSuccess && response.data == null) return null;
    final body = _payload(response);
    return _parse(() => WhatsAppLink.fromJson(body as _Json));
  }

  @override
  Future<WhatsAppHold> request(String phone) async {
    final body = _payload(
      await _network.post<_Json>(
        '/whatsapp/request-link/',
        data: {'phone': phone},
      ),
    );
    return _parse(
      () => (
        phone: body['phone'] as String,
        expiresAt: DateTime.parse(body['expires_at'] as String).toLocal(),
      ),
    );
  }

  @override
  Future<WhatsAppLink> verify(String code) async {
    final body = _payload(
      await _network.post<_Json>(
        '/whatsapp/verify-link/',
        data: {'code': code},
      ),
    );
    return _parse(() => WhatsAppLink.fromJson(body));
  }

  @override
  Future<WhatsAppLink> setAlerts(bool on) async {
    final body = _payload(
      await _network.put<_Json>(
        '/whatsapp/update-preferences/',
        data: {'notifications_enabled': on},
      ),
    );
    return _parse(() => WhatsAppLink.fromJson(body));
  }

  @override
  Future<void> unlink() async {
    final response = await _network.delete<Object?>('/whatsapp/unlink/');
    if (!response.isSuccess) _payload(response);
  }

  /// The body, or a typed failure. 400 and 422 both read as "validation"
  /// elsewhere, so the status code decides here.
  static T _payload<T>(ApiResponse<T> response) {
    if (!response.isSuccess) {
      final reason = switch (response.statusCode) {
        400 => WhatsAppLinkError.wrongCode,
        404 => WhatsAppLinkError.noCode,
        409 => WhatsAppLinkError.taken,
        422 => WhatsAppLinkError.invalidPhone,
        429 => WhatsAppLinkError.tooMany,
        _ => null,
      };
      if (reason != null) throw WhatsAppFailure(reason);
    }
    return accountPayload(response);
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
