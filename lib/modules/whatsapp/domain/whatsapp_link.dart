import '../../../core/constants/constants.dart';

/// My account's active WhatsApp number (`GET /whatsapp/get-link/`).
class WhatsAppLink {
  const WhatsAppLink({
    required this.id,
    required this.phone,
    required this.alerts,
    this.linkedAt,
  });

  factory WhatsAppLink.fromJson(Map<String, dynamic> json) => WhatsAppLink(
    id: json['id'] as String,
    phone: json['phone'] as String,
    alerts: json['notifications_enabled'] as bool,
    linkedAt: DateTime.tryParse(json['linked_at'] as String? ?? '')?.toLocal(),
  );

  final String id;

  /// E.164, such as `+2348012345678`.
  final String phone;

  /// Whether alerts reach this number (`notifications_enabled`).
  final bool alerts;
  final DateTime? linkedAt;

  WhatsAppLink withAlerts(bool on) =>
      WhatsAppLink(id: id, phone: phone, alerts: on, linkedAt: linkedAt);
}

/// A number registered with `request-link`, held until [expiresAt] while I
/// send LINK from it. The server keeps no pending state I can read back.
typedef WhatsAppHold = ({String phone, DateTime expiresAt});

/// Why linking was refused, from the API's status codes.
enum WhatsAppLinkError {
  /// 400: the code is wrong or has expired.
  wrongCode,

  /// 404: there's no pending code; send LINK first.
  noCode,

  /// 409: this account or number is already linked.
  taken,

  /// 422: the number isn't a valid international number.
  invalidPhone,

  /// 429: too many wrong codes; send LINK for a new one.
  tooMany,
}

class WhatsAppFailure implements Exception {
  const WhatsAppFailure(this.reason);
  final WhatsAppLinkError reason;

  @override
  String toString() => 'WhatsAppFailure(${reason.name})';
}

/// What the backend accepts: spaces, dots, dashes and brackets removed,
/// then `+` and 8 to 15 digits. Null when [raw] can't become that.
String? normalizeWhatsAppPhone(String raw) {
  final phone = raw.trim().replaceAll(RegExp(r'[\s.\-()]'), '');
  return RegExp(r'^\+\d{8,15}$').hasMatch(phone) ? phone : null;
}

/// A profile phone as a starting value for the number field. Local Nigerian
/// numbers such as `0803 157 4271` become `+234…`.
String suggestedWhatsAppPhone(String? raw) {
  final digits = (raw ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '+234';
  if (raw!.trim().startsWith('+')) return '+$digits';
  if (digits.length == 11 && digits.startsWith('0')) {
    return '+234${digits.substring(1)}';
  }
  return '+$digits';
}

/// `+2348031574271` → `+234 803 157 4271`; other numbers stay as they are.
String prettyWhatsAppPhone(String e164) {
  final m = RegExp(r'^\+234(\d{3})(\d{3})(\d{4})$').firstMatch(e164);
  return m == null ? e164 : '+234 ${m[1]} ${m[2]} ${m[3]}';
}

/// The bot's number as `+234…`, or null while [AppConstants] has none.
String? get whatsAppBotPhone {
  const number = AppConstants.whatsappBotNumber;
  return number.isEmpty ? null : '+$number';
}

/// A chat with the bot with [text] typed in, or null without a bot number.
Uri? whatsAppBotChat([String text = 'LINK']) {
  const number = AppConstants.whatsappBotNumber;
  if (number.isEmpty) return null;
  return Uri.https('wa.me', '/$number', {'text': text});
}

/// The commands the bot understands. Commands stay as typed; their
/// descriptions are copy keys under `whatsapp.commands`.
const whatsAppCommands = [
  ('TODAY', 'today'),
  ('TASKS', 'tasks'),
  ('TOMORROW', 'tomorrow'),
  ('CALENDAR', 'calendar'),
  ('BIRTHDAYS', 'birthdays'),
  ('CLOCKIN', 'clockin'),
  ('CLOCKOUT', 'clockout'),
  ('TASK TK-22', 'task'),
  ('START TK-22', 'start'),
  ('DONE TK-22', 'done'),
  ('SUBMIT TK-22 …', 'submit'),
  ('STOP', 'stop'),
  ('UNSTOP', 'unstop'),
  ('UNLINK', 'unlink'),
  ('HELP', 'help'),
];
