/// A guest's pass, from invited to gone.
class VisitPass {
  const VisitPass({
    required this.id,
    required this.code,
    required this.guest,
    required this.validOn,
    required this.status,
    this.purpose = '',
    this.arrivedAt,
    this.canAnswer = false,
    this.canDesk = false,
    this.phone = '',
    this.createdBy = '',
    this.desk = '',
    this.host = '',
    this.partySize = 1,
    this.holdUntil,
  });
  final String id, code, guest, purpose;

  /// The desk's name and the host's display name, when the server sends them.
  final String desk, host, phone, createdBy;
  final int partySize;

  /// When an `on_hold` pass turns into `hold_over`.
  final DateTime? holdUntil;
  final DateTime validOn;

  /// The server's status: `expected`, `waiting`, `admitted`, `on_hold`,
  /// `hold_over`, `inside`, `declined`, `left`, `expired`, `cancelled`.
  final String status;
  final DateTime? arrivedAt;

  /// Whether I (as host or desk receiver) can let them in.
  final bool canAnswer;

  /// Whether I work the front desk (gate) and can arrive or close the pass.
  final bool canDesk;

  /// Still in play: not yet closed by the guest leaving, a refusal,
  /// cancellation or expiry.
  bool get open => const {
    'expected',
    'waiting',
    'admitted',
    'on_hold',
    'hold_over',
    'inside',
  }.contains(status);

  bool get needsAnswer =>
      canAnswer && (status == 'waiting' || status == 'hold_over');

  VisitPass copyWith({
    String? status,
    DateTime? arrivedAt,
    bool? canDesk,
    DateTime? Function()? holdUntil,
  }) => VisitPass(
    id: id,
    code: code,
    guest: guest,
    validOn: validOn,
    status: status ?? this.status,
    purpose: purpose,
    arrivedAt: arrivedAt ?? this.arrivedAt,
    canAnswer: canAnswer,
    canDesk: canDesk ?? this.canDesk,
    phone: phone,
    createdBy: createdBy,
    desk: desk,
    host: host,
    partySize: partySize,
    holdUntil: holdUntil == null ? this.holdUntil : holdUntil(),
  );
}

/// How I answered a waiting guest.
enum GuestAnswer {
  admit('admit'),
  hold('hold'),
  decline('decline');

  const GuestAnswer(this.action);
  final String action;
}

/// A new invitation.
typedef GuestInvite = ({String name, DateTime day, String purpose});

/// A place guests are going, such as an estate block.
typedef VisitorDesk = ({String id, String name, String code, bool isDefault});

/// Front-desk and host steps on a pass, besides answering it.
enum PassAction {
  arrive('arrive'),
  ping('ping'),
  inside('inside'),
  leave('leave'),
  cancel('cancel');

  const PassAction(this.action);
  final String action;
}

/// The server turned an action down and said why, for example
/// "Only Finance can answer this guest."
class VisitorRefused implements Exception {
  const VisitorRefused(this.detail);
  final String detail;
  @override
  String toString() => detail;
}

/// The next half-hour slot after [now], which may fall on tomorrow.
DateTime nextVisitSlot(DateTime now) =>
    DateTime(now.year, now.month, now.day, now.hour, now.minute < 30 ? 30 : 60);
