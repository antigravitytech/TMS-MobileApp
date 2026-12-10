part of 'whatsapp_repository.dart';

/// The preview can't receive WhatsApp messages, so it plays the bot: the
/// code it "sends" after LINK is always [demoCode]. The link lasts for the
/// session.
class MockWhatsAppRepository implements WhatsAppRepository {
  static const demoCode = '123456';
  static const _maxAttempts = 5;

  static WhatsAppLink? _link;
  static WhatsAppHold? _hold;
  static int _attempts = 0;

  /// Forgets the session's link, for tests.
  static void reset() {
    _link = null;
    _hold = null;
    _attempts = 0;
  }

  Future<void> _pause() => Future.delayed(const Duration(milliseconds: 350));

  @override
  Future<WhatsAppLink?> link() async => _link;

  @override
  Future<WhatsAppHold> request(String phone) async {
    await _pause();
    if (_link != null) throw const WhatsAppFailure(WhatsAppLinkError.taken);
    final normal = normalizeWhatsAppPhone(phone);
    if (normal == null) {
      throw const WhatsAppFailure(WhatsAppLinkError.invalidPhone);
    }
    if (_hold?.phone != normal) _attempts = 0;
    return _hold = (
      phone: normal,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  @override
  Future<WhatsAppLink> verify(String code) async {
    await _pause();
    if (_link != null) throw const WhatsAppFailure(WhatsAppLinkError.taken);
    if (code != demoCode) {
      if (_attempts >= _maxAttempts) {
        throw const WhatsAppFailure(WhatsAppLinkError.tooMany);
      }
      _attempts++;
      throw WhatsAppFailure(
        _attempts >= _maxAttempts
            ? WhatsAppLinkError.tooMany
            : WhatsAppLinkError.wrongCode,
      );
    }
    final link = WhatsAppLink(
      id: 'wa-preview',
      phone: _hold?.phone ?? '+2348031204000',
      alerts: true,
      linkedAt: DateTime.now(),
    );
    _hold = null;
    _attempts = 0;
    return _link = link;
  }

  @override
  Future<WhatsAppLink> setAlerts(bool on) async {
    await _pause();
    final link = _link;
    if (link == null) throw const WhatsAppFailure(WhatsAppLinkError.noCode);
    return _link = link.withAlerts(on);
  }

  @override
  Future<void> unlink() async {
    await _pause();
    if (_link == null) throw const WhatsAppFailure(WhatsAppLinkError.noCode);
    _link = null;
  }
}
