part of 'live_project_detail_repository.dart';

List<_Json> _rows(Object? body) => switch (body) {
  final List<dynamic> list => list.cast<_Json>(),
  {'items': final List<dynamic> list} => list.cast<_Json>(),
  _ => throw const FormatException('Expected a list'),
};

/// Deliverables waiting on [me] across workspace [ws], read from every plan
/// at once as the web does. Members name submitters outside a project.
Future<List<ProjectReview>> _liveReviews(
  NetworkCallsRepository network,
  String ws,
  String me,
) async {
  final [plans, projects, people] = await Future.wait([
    network.get<Object>('/project/list-plans/$ws/'),
    network.get<Object>(
      '/project/list-projects/$ws/',
      queryParameters: {'page_size': 100},
    ),
    network.get<Object>(
      '/workspace/list-members/$ws/',
      queryParameters: {'status': 'active', 'page_size': 100},
    ),
  ]);
  requireAuthorizedResponses([plans, projects, people]);
  return LiveProjectDetailRepository._parse(() {
    final byId = {
      for (final p in _rows(accountPayload(projects)))
        if (p['id'] case final String id) id: p,
    };
    final names = {
      for (final m in _rows(accountPayload(people)))
        if (m['user'] case final _Json user)
          if (user['id'] case final String id)
            id: LiveProjectDetailRepository._name(user),
    };
    // One unreadable plan skips its own reviews, not everyone else's.
    List<ProjectReview> waiting(_Json project, _Json plan) {
      try {
        return reviewsWaiting(
          LiveProjectDetailRepository.detailFromJson(project, plan, me: me),
          draft: plan['draft'] == true,
          nameOf: (id) => names[id] ?? id,
        );
      } on TypeError {
        return const [];
      } on FormatException {
        return const [];
      }
    }

    return newestReviews([
      for (final plan in _rows(accountPayload(plans)))
        if (byId[plan['project_id']] case final project?)
          ...waiting(project, plan),
    ]);
  });
}
