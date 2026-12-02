part of 'visitors_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Guest passes over `/visitor`.
class LiveVisitorsRepository implements VisitorsRepository {
  LiveVisitorsRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The desk new invitations go to, looked up the first time.
  String? _desk;

  @override
  Duration? get polling => const Duration(seconds: 8);

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  Future<List<VisitPass>> passes({bool desk = false}) async {
    final rows = _payload(
      await _network.get<List<dynamic>>(
        '/visitor/list-passes/$_ws/',
        queryParameters: {'scope': desk ? 'desk' : 'mine'},
      ),
    );
    return _parse(() => [for (final p in rows.cast<_Json>()) _pass(p)]);
  }

  @override
  Future<List<VisitorDesk>> desks() async {
    final rows = accountPayload(
      await _network.get<List<dynamic>>('/visitor/list-desks/$_ws/'),
    );
    return _parse(
      () => [
        for (final d in rows.cast<_Json>())
          (
            id: d['id'] as String,
            name: d['name'] as String,
            code: d['code'] as String? ?? '',
            isDefault: d['is_default'] == true,
          ),
      ],
    );
  }

  @override
  Future<VisitPass> findPass(String code) async {
    final body = _payload(
      await _network.get<_Json>(
        '/visitor/find-pass/$_ws/',
        queryParameters: {'code': code.trim()},
      ),
    );
    return _parse(() => _pass(body));
  }

  @override
  Future<VisitPass> act(VisitPass pass, PassAction action) async {
    final body = _payload(
      await _network.post<_Json>(
        '/visitor/pass-action/$_ws/${Uri.encodeComponent(pass.id)}/',
        data: {'action': action.action},
      ),
    );
    return _parse(() => _pass(body));
  }

  @override
  Future<VisitPass> invite(
    GuestInvite invite, {
    String? deskId,
    bool walkIn = false,
    int partySize = 1,
    String? phone,
    String? hostId,
  }) async {
    final ws = _ws;
    final desk = deskId ?? (_desk ??= await _defaultDesk(ws));
    final body = _payload(
      await _network.post<_Json>(
        '/visitor/create-pass/$ws/',
        data: {
          'guest_name': invite.name,
          if (phone != null && phone.isNotEmpty) 'guest_phone': phone,
          'host_id': ?hostId,
          'party_size': partySize,
          if (invite.purpose.isNotEmpty) 'purpose': invite.purpose,
          'desk_id': desk,
          'valid_on': DateFormat('yyyy-MM-dd').format(invite.day),
          'arrived': walkIn,
        },
      ),
    );
    return _parse(() => _pass(body));
  }

  Future<String> _defaultDesk(String ws) async {
    final desks = accountPayload(
      await _network.get<List<dynamic>>('/visitor/list-desks/$ws/'),
    );
    return _parse(() {
      final all = desks.cast<_Json>();
      final desk =
          all.where((d) => d['is_default'] == true).firstOrNull ?? all.first;
      return desk['id'] as String;
    });
  }

  @override
  Future<VisitPass> answer(
    VisitPass pass,
    GuestAnswer answer, {
    int minutes = 10,
    String note = '',
  }) async {
    final body = _payload(
      await _network.post<_Json>(
        '/visitor/pass-action/$_ws/${Uri.encodeComponent(pass.id)}/',
        data: {
          'action': answer.action,
          if (answer == GuestAnswer.hold) 'minutes': minutes,
          if (note.isNotEmpty) 'note': note,
        },
      ),
    );
    return _parse(() => _pass(body));
  }

  /// The payload, or [VisitorRefused] with the server's sentence when an
  /// action was refused (403, 404 or 409).
  static T _payload<T>(ApiResponse<T> response) {
    final body = response.response?.data;
    if (!response.isSuccess &&
        const {403, 404, 409}.contains(response.statusCode) &&
        body is Map &&
        body['detail'] is String) {
      throw VisitorRefused(body['detail'] as String);
    }
    return accountPayload(response);
  }

  static VisitPass _pass(_Json p) => VisitPass(
    id: p['id'] as String,
    code: p['code'] as String,
    guest: p['guest_name'] as String,
    purpose: p['purpose'] as String? ?? '',
    validOn: DateTime.parse(p['valid_on'] as String),
    status: p['status'] as String,
    arrivedAt: DateTime.tryParse(p['arrived_at'] as String? ?? '')?.toLocal(),
    canAnswer: p['can_answer'] == true,
    canDesk: p['can_desk'] == true,
    desk: p['desk'] is Map ? (p['desk'] as Map)['name'] as String? ?? '' : '',
    createdBy: p['created_by'] is Map
        ? p['created_by']['id'] as String? ?? ''
        : '',
    phone: p['guest_phone'] as String? ?? '',
    host: _name(p['host']),
    partySize: p['party_size'] as int? ?? 1,
    holdUntil: DateTime.tryParse(p['hold_until'] as String? ?? '')?.toLocal(),
  );

  static String _name(Object? user) => user is Map
      ? [
          user['first_name'],
          user['last_name'],
        ].whereType<String>().where((part) => part.isNotEmpty).join(' ')
      : '';

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on StateError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
