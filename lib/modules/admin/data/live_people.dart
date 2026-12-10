part of 'live_admin_repository.dart';

/// Profiles, teams and reporting lines over `/people`.
mixin _LivePeople {
  NetworkCallsRepository get _network;
  String get _ws;

  /// Adds each member's team, manager and contact details from the people
  /// directory, which the member list lacks. Members stay as they are when
  /// the directory can't be read.
  Future<List<WorkspaceMember>> _withProfiles(
    List<WorkspaceMember> members,
  ) async {
    final response = await _network.get<Object>(
      '/people/list-people/$_ws/',
      queryParameters: {'page_size': 100},
    );
    final data = response.data;
    if (!response.isSuccess || data == null) return members;
    final people = <String, _Json>{
      for (final p in _rows(data))
        if (p['id'] case final String id) id: p,
    };
    return [
      for (final m in members)
        if (people[m.userId] case final p?) _profiled(m, p) else m,
    ];
  }

  WorkspaceMember _profiled(WorkspaceMember m, _Json p) {
    final team = p['team'] as _Json?;
    final manager = p['reports_to'] as _Json?;
    final teams = p['teams'] as List<Object?>?;
    final first = team ?? teams?.whereType<_Json>().firstOrNull;
    return m.copyWith(
      jobTitle: p['job_title'] as String? ?? m.jobTitle,
      team: first?['name'] as String? ?? '',
      teamId: first?['id'] as String? ?? '',
      reportsTo: LiveAdminRepository._name(manager),
      reportsToId: manager?['id'] as String? ?? '',
      phone: p['phone'] as String? ?? '',
      location: p['location'] as String? ?? '',
    );
  }

  Future<WorkspaceMember> updatePerson(
    WorkspaceMember member,
    PersonEdit edit,
  ) async {
    if (member.userId.isEmpty) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final body = accountPayload(
      await _network.put<_Json>(
        '/people/update-person/$_ws/${Uri.encodeComponent(member.userId)}/',
        data: {
          'first_name': edit.firstName,
          'last_name': edit.lastName,
          'job_title': edit.jobTitle,
          'phone': edit.phone.isEmpty ? null : edit.phone,
          // Not in the backend docs; the web sends it the same way.
          'location': edit.location.isEmpty ? null : edit.location,
          'team_id': edit.teamId,
          'reports_to_id': edit.reportsToId,
        },
      ),
    );
    return _parse(() {
      final name = LiveAdminRepository._name(body);
      // The detail lists every team; show the one just picked.
      final picked = [
        for (final t in (body['teams'] as List<Object?>? ?? const []))
          if (t is _Json && t['id'] == edit.teamId) t,
      ].firstOrNull;
      return _profiled(member, {...body, 'team': ?picked}).copyWith(
        name: name.isEmpty ? member.name : name,
        phone: body['phone'] as String? ?? edit.phone,
        location: body['location'] as String? ?? edit.location,
      );
    });
  }
}
