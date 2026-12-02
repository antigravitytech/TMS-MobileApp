import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/authorized_download.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/guest_visit.dart';
import '../domain/visit_pass.dart';
import '../domain/visitor_setup.dart';
import 'guest_visits_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Self check-in over `/guest-checkin`.
class LiveGuestVisitsRepository implements GuestVisitsRepository {
  const LiveGuestVisitsRepository(
    this._network,
    this._download, {
    this.workspace,
  });

  final NetworkCallsRepository _network;
  final AuthorizedDownload _download;
  final AccountWorkspace? workspace;

  static final _day = DateFormat('yyyy-MM-dd');

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  /// Refusals carry the server's sentence; other failures stay typed.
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

  /// A write whose success may have no body.
  Future<void> _write(Future<ApiResponse<Object>> call) async {
    final response = await call;
    if (!response.isSuccess) _payload(response);
  }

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

  static String _name(Object? user) => user is Map
      ? '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim()
      : '';

  static GuestVisit _visit(_Json v) => GuestVisit(
    id: v['id'] as String,
    guest: v['guest_name'] as String? ?? '',
    partySize: (v['party_size'] as num?)?.toInt() ?? 1,
    reason: v['reason_category'] as String? ?? '',
    note: v['reason_note'] as String? ?? '',
    host: v['host_name'] as String? ?? _name(v['host']),
    location:
        v['location_name'] as String? ??
        (v['location'] as _Json?)?['name'] as String? ??
        '',
    phone: v['phone'] as String? ?? '',
    email: v['email'] as String? ?? '',
    checkInAt: DateTime.parse(v['check_in_at'] as String).toLocal(),
    checkOutAt: DateTime.tryParse(
      v['check_out_at'] as String? ?? '',
    )?.toLocal(),
    status: VisitStatus.parse(v['status'] as String? ?? 'IN_BUILDING'),
    flagged: v['flagged'] == true,
  );

  Map<String, dynamic> _query(VisitFilter f) => {
    'date_from': _day.format(f.from),
    'date_to': _day.format(f.to),
    'status': ?f.status?.code,
    'reason': ?f.reason,
    if (f.search.trim().isNotEmpty) 'search': f.search.trim(),
  };

  @override
  Future<VisitCapabilities> capabilities() async {
    final a = _payload(
      await _network.get<_Json>('/guest-checkin/my-access/$_ws/'),
    );
    return (
      view: a['can_view'] == true,
      checkout: a['can_checkout'] == true,
      flag: a['can_flag'] == true,
      voidVisit: a['can_void'] == true,
      delete: a['can_delete'] == true,
      export: a['can_export'] == true,
    );
  }

  @override
  Future<List<GuestVisit>> visits(VisitFilter filter) async {
    final body = _payload(
      await _network.get<Object>(
        '/guest-checkin/list-visits/$_ws/',
        queryParameters: {..._query(filter), 'page_size': 100},
      ),
    );
    return _parse(() => [for (final v in _rows(body)) _visit(v)]);
  }

  @override
  Future<InBuilding> inBuilding() async {
    final body = _payload(
      await _network.get<_Json>('/guest-checkin/in-building/$_ws/'),
    );
    return _parse(
      () => (
        people: (body['total_people'] as num?)?.toInt() ?? 0,
        visits: [
          for (final v in _rows(body)) _visit({'status': 'IN_BUILDING', ...v}),
        ],
      ),
    );
  }

  String _id(GuestVisit v) => Uri.encodeComponent(v.id);

  @override
  Future<GuestVisit> checkOut(GuestVisit visit, {String note = ''}) async {
    await _write(
      _network.post<Object>(
        '/guest-checkin/checkout-visit/$_ws/${_id(visit)}/',
        data: {'note': note},
      ),
    );
    return visit.copyWith(
      status: VisitStatus.forceCheckedOut,
      checkOutAt: DateTime.now(),
    );
  }

  @override
  Future<GuestVisit> flag(
    GuestVisit visit,
    bool flagged, {
    String note = '',
  }) async {
    await _write(
      _network.post<Object>(
        '/guest-checkin/flag-visit/$_ws/${_id(visit)}/',
        data: {'flagged': flagged, 'note': note},
      ),
    );
    return visit.copyWith(flagged: flagged);
  }

  @override
  Future<GuestVisit> voidVisit(GuestVisit visit, {String note = ''}) async {
    await _write(
      _network.post<Object>(
        '/guest-checkin/void-visit/$_ws/${_id(visit)}/',
        data: {'note': note},
      ),
    );
    return visit.copyWith(status: VisitStatus.voided);
  }

  @override
  Future<void> delete(GuestVisit visit) => _write(
    _network.delete<Object>('/guest-checkin/delete-visit/$_ws/${_id(visit)}/'),
  );

  Future<Uint8List> _bytes(String path, [Map<String, dynamic>? query]) async {
    final response = await _download.get(path, queryParameters: query);
    if (response.isSuccess && response.data != null) return response.data!;
    throw AccountFailure(
      response.failureType ?? NetworkFailureType.invalidResponse,
    );
  }

  @override
  Future<Uint8List> export(VisitFilter filter, ExportFormat format) => _bytes(
    '/guest-checkin/export-visits/$_ws/',
    {..._query(filter), 'format': format.name},
  );

  @override
  Future<List<GuestLocation>> locations() async {
    final body = _payload(
      await _network.get<Object>(
        '/guest-checkin/list-locations/$_ws/',
        queryParameters: {'page': 1, 'page_size': 100},
      ),
    );
    return _parse(
      () => [
        for (final l in _rows(body))
          (
            id: l['id'] as String,
            name: l['name'] as String? ?? '',
            address: l['address'] as String? ?? '',
          ),
      ],
    );
  }

  @override
  Future<void> saveLocation({
    String? id,
    required String name,
    String address = '',
  }) => _write(
    id == null
        ? _network.post<Object>(
            '/guest-checkin/create-location/$_ws/',
            data: {'name': name, 'address': address},
          )
        : _network.put<Object>(
            '/guest-checkin/update-location/$_ws/${Uri.encodeComponent(id)}/',
            data: {'name': name, 'address': address},
          ),
  );

  @override
  Future<void> deleteLocation(GuestLocation location) => _write(
    _network.delete<Object>(
      '/guest-checkin/delete-location/$_ws/${Uri.encodeComponent(location.id)}/',
    ),
  );

  @override
  Future<Uint8List> asset(EntryPoint entry, EntryAsset asset) {
    final id = Uri.encodeComponent(entry.id);
    return switch (asset) {
      EntryAsset.png => _bytes('/guest-checkin/get-entry-point-qr/$_ws/$id/', {
        'format': 'png',
      }),
      EntryAsset.posterA4 => _bytes(
        '/guest-checkin/get-entry-point-poster/$_ws/$id/',
        {'paper': 'a4'},
      ),
      EntryAsset.posterLetter => _bytes(
        '/guest-checkin/get-entry-point-poster/$_ws/$id/',
        {'paper': 'letter'},
      ),
    };
  }
}
