/// How a self check-in visit stands, as the server names it.
enum VisitStatus {
  inBuilding('IN_BUILDING'),
  checkedOut('CHECKED_OUT'),
  forceCheckedOut('FORCE_CHECKED_OUT'),
  autoClosed('AUTO_CLOSED'),
  voided('VOIDED');

  const VisitStatus(this.code);
  final String code;
  static VisitStatus parse(String? code) =>
      values.firstWhere((s) => s.code == code, orElse: () => checkedOut);
}

/// One guest's self check-in from a printed code.
class GuestVisit {
  const GuestVisit({
    required this.id,
    required this.guest,
    required this.checkInAt,
    required this.status,
    this.partySize = 1,
    this.reason = '',
    this.note = '',
    this.host = '',
    this.location = '',
    this.phone = '',
    this.email = '',
    this.checkOutAt,
    this.flagged = false,
  });

  final String id, guest, reason, note, host, location, phone, email;
  final int partySize;
  final DateTime checkInAt;
  final DateTime? checkOutAt;
  final VisitStatus status;
  final bool flagged;

  GuestVisit copyWith({
    VisitStatus? status,
    DateTime? checkOutAt,
    bool? flagged,
  }) => GuestVisit(
    id: id,
    guest: guest,
    checkInAt: checkInAt,
    status: status ?? this.status,
    partySize: partySize,
    reason: reason,
    note: note,
    host: host,
    location: location,
    phone: phone,
    email: email,
    checkOutAt: checkOutAt ?? this.checkOutAt,
    flagged: flagged ?? this.flagged,
  );
}

/// What I may do with self check-in visits.
typedef VisitCapabilities = ({
  bool view,
  bool checkout,
  bool flag,
  bool voidVisit,
  bool delete,
  bool export,
});

/// A branch or entrance with its own printed code.
typedef GuestLocation = ({String id, String name, String address});

/// Visitor log filters; null means any.
typedef VisitFilter = ({
  VisitStatus? status,
  String? reason,
  String search,
  DateTime from,
  DateTime to,
});

/// Who is inside now; [people] counts whole groups.
typedef InBuilding = ({int people, List<GuestVisit> visits});

enum ExportFormat { csv, xlsx }

/// A printable asset for an entry point.
enum EntryAsset { png, posterA4, posterLetter }
