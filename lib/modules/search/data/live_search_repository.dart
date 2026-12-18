part of 'search_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Searches tasks, projects and people in parallel; the API has no single
/// search endpoint.
class LiveSearchRepository implements SearchRepository {
  const LiveSearchRepository(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// Shorter queries aren't sent.
  static const minLength = 2;
  static const _pageSize = 5;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  @override
  List<String> get suggestedRecent => const [];

  @override
  Future<List<SearchProject>> featured() async => const [];

  List<_Json> _rows(ApiResponse<Object?> response) =>
      switch (accountPayload(response)) {
        final List list => list.cast<_Json>(),
        final Map map => (map['items'] as List).cast<_Json>(),
        _ => throw const FormatException(),
      };

  @override
  Future<SearchResults> search(String query) async {
    final term = query.trim();
    if (term.length < minLength) return const SearchResults();
    final ws = _ws;
    final responses = await Future.wait([
      for (final endpoint in [
        'task/list-tasks',
        'project/list-projects',
        'people/list-people',
      ])
        _network.get<Object?>(
          '/$endpoint/$ws/',
          queryParameters: {'search': term, 'page_size': _pageSize},
        ),
    ]);
    requireAuthorizedResponses(responses);
    return _parse(() {
      final [tasks, projects, people] = responses.map(_rows).toList();
      return SearchResults(
        tasks: [
          for (final t in tasks) (task: taskItemFromJson(t), detailKey: null),
        ],
        projects: [
          for (final p in projects)
            (project: projectItemFromJson(p), detailKey: null),
        ],
        people: [
          for (final p in people)
            // Pending invites have no account to message yet.
            if (p['status'] == 'active' && p['is_signup_request'] != true)
              SearchPerson(
                id: p['id'] as String,
                name: [
                  p['first_name'],
                  p['last_name'],
                ].whereType<String>().where((s) => s.isNotEmpty).join(' '),
                jobTitle: p['job_title'] as String? ?? '',
                team: (p['team'] as _Json?)?['name'] as String? ?? '',
                photo: switch (p['photo'] ?? (p['user'] as _Json?)?['photo']) {
                  final String url => url,
                  _ => null,
                },
              ),
        ],
      );
    });
  }

  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
