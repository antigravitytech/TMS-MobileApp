import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/whatsapp_link.dart';

part 'live_whatsapp_repository.dart';
part 'mock_whatsapp_repository.dart';

final whatsAppRepositoryProvider = Provider<WhatsAppRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) return MockWhatsAppRepository();
  return LiveWhatsAppRepository(ref.watch(networkCallsRepositoryProvider));
});

/// My account's WhatsApp number (`/whatsapp/…`). One number per account,
/// not per workspace. Refused links throw [WhatsAppFailure]; other errors
/// throw [AccountFailure].
abstract class WhatsAppRepository {
  /// The active link, or null when no number is linked.
  Future<WhatsAppLink?> link();

  /// Registers [phone] (E.164) for linking. Sends nothing: the person still
  /// sends LINK on WhatsApp to get the code.
  Future<WhatsAppHold> request(String phone);

  /// Claims the number that the bot gave [code] to.
  Future<WhatsAppLink> verify(String code);

  Future<WhatsAppLink> setAlerts(bool on);
  Future<void> unlink();
}
