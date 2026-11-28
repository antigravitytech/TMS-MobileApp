part of 'family_space_repository.dart';

typedef _Json = Map<String, dynamic>;

/// The family hub over the space, family home, school diary and
/// workspace members, projected into the workspace the screens render.
/// Actions go to `/home/family-action` and return the family home, which
/// replaces only that part.
class LiveFamilySpaceRepository implements FamilySpaceRepository {
  LiveFamilySpaceRepository(this._network, {required this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  /// The last payloads, so an action only replaces the family home.
  final _payloads = <String, Object?>{};
  final _failed = <String>{};
  bool _canManage = false;

  AccountWorkspace _family(String id) {
    final active = workspace;
    if (active?.id != id || active?.kind != 'family') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return active!;
  }

  String _path(String action, AccountWorkspace space) =>
      '/$action/${Uri.encodeComponent(space.id)}/';

  @override
  Future<FamilyHub> load(String workspaceId) async {
    final space = _family(workspaceId);
    final requests = {
      'space': ('home/get-space', null),
      'family': ('home/get-family', null),
      'school': ('school/list-items', null),
      'members': (
        'workspace/list-members',
        {'status': 'active', 'page_size': 100},
      ),
      'workspace': ('workspace/get-workspace', null),
      'context': ('people/my-context', null),
    };
    final responses = await Future.wait([
      for (final MapEntry(:key, value: (path, query)) in requests.entries)
        _network
            .get<Object?>(_path(path, space), queryParameters: query)
            .then((r) => (key, r)),
    ]);
    requireAuthorizedResponses(responses.map((entry) => entry.$2));
    _payloads.clear();
    _failed.clear();
    for (final (key, response) in responses) {
      // The family home and members are needed; the rest may fail alone.
      if (key == 'family' || key == 'members' || !response.hasData) {
        if (key == 'family' || key == 'members') {
          _payloads[key] = accountPayload(response);
          continue;
        }
        _failed.add(key);
        continue;
      }
      _payloads[key] = response.data;
    }
    final role = dashboardObject(_payloads['context'])['role'];
    _canManage = role == 'owner' || role == 'admin';
    return _hub(space);
  }

  Future<FamilyHub> _act(String workspaceId, _Json body) async {
    final space = _family(workspaceId);
    _payloads['family'] = await postFamilyAction(_network, space.id, body);
    return _hub(space);
  }

  String _userId(WorkspaceRecord person) =>
      person.fields['userId'] ??
      (throw const AccountFailure(NetworkFailureType.validation));

  @override
  Future<FamilyHub> addErrand(
    String workspaceId, {
    required String who,
    required String title,
    int issued = 0,
  }) => _act(workspaceId, familyAddErrand(who, title, issued));

  @override
  Future<FamilyHub> changeReceived(
    String workspaceId,
    WorkspaceRecord errand,
  ) => _act(workspaceId, familyChangeReceived(errand.id));

  @override
  Future<FamilyHub> addReward(String workspaceId, String name, int cost) =>
      _act(workspaceId, {'action': 'add_reward', 'name': name, 'cost': cost});

  @override
  Future<FamilyHub> redeem(
    String workspaceId,
    WorkspaceRecord reward,
    WorkspaceRecord person,
  ) => _act(workspaceId, {
    'action': 'redeem',
    'user_id': _userId(person),
    'reward_id': reward.id,
  });

  @override
  Future<FamilyHub> award(
    String workspaceId,
    WorkspaceRecord person,
    int points,
  ) => _act(workspaceId, familyAwardPoints(_userId(person), points));

  @override
  Future<FamilyHub> logVisitor(String workspaceId, String name) =>
      _act(workspaceId, {'action': 'add_visitor', 'name': name});

  @override
  Future<FamilyHub> decideVisitor(
    String workspaceId,
    WorkspaceRecord visitor, {
    required bool allow,
  }) => _act(workspaceId, familyVisitorDecision(visitor.id, allow: allow));

  FamilyHub _hub(AccountWorkspace space) {
    try {
      return FamilyHub(_project(space), canManage: _canManage);
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  LocalWorkspace _project(AccountWorkspace space) {
    final family = dashboardObject(_payloads['family']);
    // Chores, school, rewards and the household's workspace name come from
    // the shared projection; errands are mapped here from their own fields.
    final base = projectLiveWorkspace(
      LiveHomeData(space, {
        ..._payloads,
        'family': {...family, 'errands': []},
      }, _failed),
    );
    final people = familyHouseholdRecords(
      _payloads['members'],
      _payloads['workspace'],
    );
    final names = {
      for (final p in people) ?p.fields['userId']: familyFirstName(p),
    };
    return base.copyWith(
      records: [
        ...base.records.where(
          (r) =>
              r.section != WorkspaceSection.household &&
              r.section != WorkspaceSection.errands &&
              r.section != WorkspaceSection.visitors,
        ),
        ...people,
        for (final e in dashboardRows(family['errands'])) familyErrandRecord(e),
        if (family['visitor'] case final _Json v) familyVisitorRecord(v),
      ],
      pointBalances: {
        for (final p in dashboardRows(family['points']))
          ?names[p['user_id']]: dashboardInteger(p['points']),
      },
    );
  }
}
