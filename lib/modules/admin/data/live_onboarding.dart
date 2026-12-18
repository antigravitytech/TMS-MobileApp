part of 'live_admin_repository.dart';

/// Signup links, join requests and bulk invites over `/workspace` and
/// `/people`.
mixin _LiveOnboarding {
  NetworkCallsRepository get _network;
  AuthorizedDownload? get download;
  String get _ws;
  Future<T> _get<T>(String path, [Map<String, dynamic>? query]);

  Future<List<JoinRequest>> joinRequests() async {
    final body = await _get<Object>('/people/list-people/$_ws/', {
      'status': 'pending',
      'page_size': 100,
    });
    return _parse(
      () => [
        for (final p in _rows(body))
          if (p['is_signup_request'] == true)
            (
              membershipId: p['membership_id'] as String,
              name: LiveAdminRepository._name(p),
              email: p['email'] as String? ?? '',
              jobTitle: p['job_title'] as String? ?? '',
              verified: p['is_verified'] == true,
              photo: p['photo'] as String?,
            ),
      ],
    );
  }

  Future<void> answerJoinRequest(JoinRequest r, {required bool approve}) async {
    accountPayload(
      await _network.post<Object>(
        '/workspace/${approve ? 'approve' : 'reject'}-signup/$_ws/${Uri.encodeComponent(r.membershipId)}/',
      ),
    );
  }

  static SignupLink _link(Object? body) => _parse(() {
    final b = body as Map;
    return (
      enabled: b['enabled'] == true,
      url: b['signup_url'] as String? ?? '',
    );
  });

  Future<SignupLink> signupLink() async =>
      _link(await _get<Object>('/workspace/get-signup-link/$_ws/'));

  Future<SignupLink> setSignupLink({required bool enabled}) async => _link(
    accountPayload(
      await _network.put<Object>(
        '/workspace/update-signup-settings/$_ws/',
        data: {'enabled': enabled},
      ),
    ),
  );

  Future<SignupLink> regenerateSignupLink() async => _link(
    accountPayload(
      await _network.post<Object>('/workspace/regenerate-signup-link/$_ws/'),
    ),
  );

  static BulkResult _result(Object? body) => _parse(() {
    final b = body as Map;
    final invited = (b['invited'] as List? ?? const []).cast<Map>();
    return (
      total: (b['total_rows'] as num?)?.toInt() ?? invited.length,
      invited: [for (final i in invited) '${i['email']}'],
      skipped: [
        for (final s in (b['skipped'] as List? ?? const []).cast<Map>())
          (
            row: (s['row'] as num?)?.toInt(),
            email: '${s['email'] ?? ''}',
            reason: '${s['reason'] ?? ''}',
          ),
      ],
    );
  });

  Future<BulkResult> bulkInvite(List<MemberInvite> invites) async => _result(
    accountPayload(
      await _network.post<Object>(
        '/people/bulk-invite/$_ws/',
        data: {
          'items': [
            for (final i in invites)
              {
                'email': i.email,
                if (i.firstName.isNotEmpty) 'first_name': i.firstName,
                if (i.lastName.isNotEmpty) 'last_name': i.lastName,
                if (i.jobTitle.isNotEmpty) 'job_title': i.jobTitle,
                'role': i.role.name,
              },
          ],
        },
      ),
    ),
  );

  Future<BulkResult> uploadCsv(String path, String name) async => _result(
    accountPayload(
      await _network.post<Object>(
        '/people/bulk-upload/$_ws/',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(path, filename: name),
        }),
      ),
    ),
  );

  Future<Uint8List> csvTemplate() async {
    final response = await download!.get(
      '/people/get-bulk-upload-template/$_ws/',
    );
    if (response.isSuccess && response.data != null) return response.data!;
    throw AccountFailure(
      response.failureType ?? NetworkFailureType.invalidResponse,
    );
  }
}
