import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/visit_pass.dart';
import '../domain/visitor_setup.dart';
import 'visitor_setup_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Desks over `/visitor` and self check-in over `/guest-checkin`.
class LiveVisitorSetupRepository implements VisitorSetupRepository {
  const LiveVisitorSetupRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  /// Turns a refusal into the server's sentence, as the visitors guide asks.
  T _payload<T>(ApiResponse<T> response) {
    if (!response.hasData &&
        const {403, 404, 409}.contains(response.statusCode)) {
      final body = response.response?.data;
      if (body is Map && body['detail'] is String) {
        throw VisitorRefused(body['detail'] as String);
      }
    }
    return accountPayload(response);
  }

  static String _name(Object? user) => user is Map
      ? '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim()
      : '';

  static List<_Json> _rows(Object? body) => switch (body) {
    final List list => list.cast<_Json>(),
    final Map map => (map['items'] as List).cast<_Json>(),
    _ => throw const FormatException(),
  };

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<List<DeskSetup>> desks() async {
    final body = _payload(
      await _network.get<Object>('/visitor/list-desks/$_ws/'),
    );
    return _parse(
      () => [
        for (final d in _rows(body))
          DeskSetup(
            id: d['id'] as String,
            name: d['name'] as String? ?? '',
            code: d['code'] as String? ?? '',
            directions: d['directions'] as String? ?? '',
            receivers: [
              for (final r
                  in (d['receivers'] as List? ?? const []).cast<_Json>())
                (r['id'] as String, _name(r)),
            ],
            isDefault: d['is_default'] == true,
          ),
      ],
    );
  }

  @override
  Future<void> saveDesk(DeskSetup desk) async {
    final response = await _network.put<Object>(
      '/visitor/save-desk/$_ws/',
      data: {
        'id': desk.id,
        'name': desk.name,
        'code': desk.code.toUpperCase(),
        'directions': desk.directions,
        'is_default': desk.isDefault,
        'receiver_ids': [for (final r in desk.receivers) r.$1],
      },
    );
    // The response body is null on success.
    if (!response.isSuccess) _payload(response);
  }

  @override
  Future<void> deleteDesk(DeskSetup desk) async {
    final response = await _network.delete<Object>(
      '/visitor/delete-desk/$_ws/${Uri.encodeComponent(desk.id!)}/',
    );
    if (!response.isSuccess) _payload(response);
  }

  static CheckinSettings _settings(_Json s) => CheckinSettings(
    enabled: s['is_enabled'] == true,
    displayName: s['display_name'] as String? ?? '',
    welcome: s['welcome_message'] as String? ?? '',
    consent: s['consent_text'] as String? ?? '',
    privacyUrl: s['privacy_policy_url'] as String? ?? '',
    reasons: [for (final r in s['reasons'] as List? ?? const []) '$r'],
    hostSearch: s['host_search_enabled'] != false,
    hostScope: HostScope.parse(s['host_scope'] as String?),
    emailHost: s['host_notifications'] != false,
    collectPhone: s['collect_phone'] != false,
    collectEmail: s['collect_email'] != false,
    autoClose: s['auto_close_time'] as String? ?? '23:59',
    retentionDays: (s['retention_days'] as num?)?.toInt() ?? 90,
    hostIds: [
      for (final id in s['host_member_ids'] as List? ?? const []) '$id',
    ],
    perPhone: (s['checkin_limit_per_ip'] as num?)?.toInt() ?? 10,
    perOrg: (s['org_limit_per_10min'] as num?)?.toInt() ?? 30,
    codeAttempts: (s['code_attempt_limit'] as num?)?.toInt() ?? 5,
    flagUnder: (s['flag_under_seconds'] as num?)?.toInt() ?? 60,
  );

  @override
  Future<CheckinSettings> settings() async {
    final body = _payload(
      await _network.get<_Json>('/guest-checkin/get-settings/$_ws/'),
    );
    return _parse(() => _settings(body));
  }

  @override
  Future<CheckinSettings> saveSettings(CheckinSettings s) async {
    final response = await _network.put<Object>(
      '/guest-checkin/update-settings/$_ws/',
      data: {
        'is_enabled': s.enabled,
        'display_name': s.displayName,
        'welcome_message': s.welcome,
        'consent_text': s.consent,
        'privacy_policy_url': s.privacyUrl.isEmpty ? null : s.privacyUrl,
        'reasons': s.reasons,
        'host_search_enabled': s.hostSearch,
        if (s.hostScope != HostScope.custom) 'host_scope': s.hostScope.code,
        'host_notifications': s.emailHost,
        'collect_phone': s.collectPhone,
        'collect_email': s.collectEmail,
        'auto_close_time': s.autoClose,
        'retention_days': s.retentionDays,
      },
    );
    // A save may answer with the settings, or with nothing.
    final body = response.isSuccess ? response.data : _payload(response);
    return body is Map ? _parse(() => _settings(body.cast())) : s;
  }

  @override
  Future<List<EntryPoint>> entryPoints() async {
    final body = _payload(
      await _network.get<Object>(
        '/guest-checkin/list-entry-points/$_ws/',
        queryParameters: {
          'include_inactive': true,
          'page': 1,
          'page_size': 100,
        },
      ),
    );
    final entries = _parse(
      () => [
        for (final e in _rows(body))
          EntryPoint(
            id: e['id'] as String,
            slug: e['slug'] as String? ?? '',
            url: e['url'] as String? ?? '',
            location: (e['location'] as _Json?)?['name'] as String? ?? '',
            active: e['active'] != false,
          ),
      ],
    );
    return entries
      ..sort((a, b) => (a.active == b.active) ? 0 : (a.active ? -1 : 1));
  }

  @override
  Future<void> regenerate(EntryPoint entry) async {
    final response = await _network.post<Object>(
      '/guest-checkin/regenerate-entry-point/$_ws/${Uri.encodeComponent(entry.id)}/',
      data: {'confirmation': entry.slug},
    );
    if (!response.isSuccess) _payload(response);
  }

  @override
  Future<List<GuestAccess>> access() async {
    final body = _payload(
      await _network.get<Object>('/guest-checkin/list-access/$_ws/'),
    );
    return _parse(
      () => [
        for (final m in _rows(body))
          () {
            final user = (m['user'] as _Json?) ?? m;
            return (
              id: (user['id'] ?? m['user_id']) as String,
              name: _name(user),
              email: user['email'] as String? ?? '',
              photo: user['photo'] as String?,
              role: switch (m['effective_role']) {
                'owner' || 'admin' => GuestRole.full,
                'security' => GuestRole.security,
                'reception' => GuestRole.reception,
                _ => GuestRole.none,
              },
            );
          }(),
      ],
    );
  }

  @override
  Future<void> setAccess(GuestAccess person, GuestRole role) async {
    final response = await _network.put<Object>(
      '/guest-checkin/set-access/$_ws/${Uri.encodeComponent(person.id)}/',
      data: {
        'role': switch (role) {
          GuestRole.security => 'security',
          GuestRole.reception => 'reception',
          _ => null,
        },
      },
    );
    if (!response.isSuccess) _payload(response);
  }

  @override
  Future<List<GuestAuditEntry>> auditLog({String? action}) async {
    final body = _payload(
      await _network.get<Object>(
        '/guest-checkin/list-audit-log/$_ws/',
        queryParameters: {'action': ?action, 'page_size': 100},
      ),
    );
    return _parse(
      () => [
        for (final e in _rows(body))
          (
            at:
                DateTime.tryParse(
                  (e['created_at'] ?? e['at'] ?? '') as String,
                )?.toLocal() ??
                DateTime.now(),
            action: e['action'] as String? ?? '',
            actor: _name(e['actor']),
            detail: '${e['note'] ?? e['detail'] ?? ''}',
          ),
      ],
    );
  }
}
