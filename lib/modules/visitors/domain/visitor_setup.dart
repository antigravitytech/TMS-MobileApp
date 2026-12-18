/// A desk guests come to, with the people who answer for it.
class DeskSetup {
  const DeskSetup({
    this.id,
    required this.name,
    required this.code,
    this.directions = '',
    this.receivers = const [],
    this.isDefault = false,
  });

  /// Null until the desk is saved.
  final String? id;
  final String name, code, directions;

  /// `(user id, name)` of everyone who answers this desk's guests.
  final List<(String, String)> receivers;
  final bool isDefault;
}

/// A permanent self check-in code: the organisation's or a location's.
class EntryPoint {
  const EntryPoint({
    required this.id,
    required this.slug,
    required this.url,
    this.location = '',
    this.active = true,
  });
  final String id, slug, url, location;
  final bool active;
}

enum HostScope {
  all('all_members'),
  admins('owners_admins'),
  custom('custom');

  const HostScope(this.code);
  final String code;
  static HostScope parse(String? code) =>
      values.firstWhere((s) => s.code == code, orElse: () => all);
}

/// How the guest page and self check-in work.
class CheckinSettings {
  const CheckinSettings({
    this.enabled = true,
    this.displayName = '',
    this.welcome = '',
    this.consent = '',
    this.privacyUrl = '',
    this.reasons = const [],
    this.hostSearch = true,
    this.hostScope = HostScope.all,
    this.emailHost = true,
    this.collectPhone = true,
    this.collectEmail = true,
    this.autoClose = '23:59',
    this.retentionDays = 90,
    this.hostIds = const [],
    this.perPhone = 10,
    this.perOrg = 30,
    this.codeAttempts = 5,
    this.flagUnder = 60,
  });

  final bool enabled, hostSearch, emailHost, collectPhone, collectEmail;
  final String displayName, welcome, consent, privacyUrl;
  final List<String> reasons;
  final HostScope hostScope;

  /// `HH:MM`, when visits still open are closed.
  final String autoClose;
  final int retentionDays;

  /// The people guests can pick when [hostScope] is custom.
  final List<String> hostIds;

  /// Check-ins per phone and for the organisation in 10 minutes, wrong
  /// check-out codes before a pause, and the seconds under which a visit
  /// is flagged.
  final int perPhone, perOrg, codeAttempts, flagUnder;

  CheckinSettings copyWith({
    bool? enabled,
    String? displayName,
    String? welcome,
    String? consent,
    String? privacyUrl,
    List<String>? reasons,
    bool? hostSearch,
    HostScope? hostScope,
    bool? emailHost,
    bool? collectPhone,
    bool? collectEmail,
    String? autoClose,
    int? retentionDays,
    List<String>? hostIds,
    int? perPhone,
    int? perOrg,
    int? codeAttempts,
    int? flagUnder,
  }) => CheckinSettings(
    enabled: enabled ?? this.enabled,
    displayName: displayName ?? this.displayName,
    welcome: welcome ?? this.welcome,
    consent: consent ?? this.consent,
    privacyUrl: privacyUrl ?? this.privacyUrl,
    reasons: reasons ?? this.reasons,
    hostSearch: hostSearch ?? this.hostSearch,
    hostScope: hostScope ?? this.hostScope,
    emailHost: emailHost ?? this.emailHost,
    collectPhone: collectPhone ?? this.collectPhone,
    collectEmail: collectEmail ?? this.collectEmail,
    autoClose: autoClose ?? this.autoClose,
    retentionDays: retentionDays ?? this.retentionDays,
    hostIds: hostIds ?? this.hostIds,
    perPhone: perPhone ?? this.perPhone,
    perOrg: perOrg ?? this.perOrg,
    codeAttempts: codeAttempts ?? this.codeAttempts,
    flagUnder: flagUnder ?? this.flagUnder,
  );
}

/// What someone may do with guests.
enum GuestRole { full, security, reception, none }

typedef GuestAccess = ({
  String id,
  String name,
  String email,
  GuestRole role,
  String? photo,
});

/// One admin action on guest records.
typedef GuestAuditEntry = ({
  DateTime at,
  String action,
  String actor,
  String detail,
});

/// The audit actions, as the server names them.
const guestAuditActions = [
  'FORCE_CHECKOUT',
  'VOID',
  'FLAG',
  'DELETE',
  'EXPORT',
  'REGENERATE_QR',
  'SETTINGS_CHANGE',
  'LOCATION_CHANGE',
  'RETENTION_PURGE',
];
