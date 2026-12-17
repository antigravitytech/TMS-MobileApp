part of 'project_setup_repository.dart';

/// Templates over `list-templates`, `save-template` and `delete-template`;
/// drafts over `list-drafts`, `save-draft` and `delete-draft`, with a copy
/// on this device.
class LiveProjectSetup implements ProjectSetupRepository {
  const LiveProjectSetup(this._network, {required this.me, this.workspace});

  final NetworkCallsRepository _network;
  final String me;
  final AccountWorkspace? workspace;

  static String _e(String id) => Uri.encodeComponent(id);

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return _e(id);
  }

  @override
  Future<List<ProjectTemplate>> templates() async => [
    for (final t in projectRows(
      accountPayload(
        await _network.get<Object>('/project/list-templates/$_ws/'),
      ),
    ))
      ProjectTemplate.fromJson(t),
  ];

  @override
  Future<ProjectTemplate> saveTemplate(ProjectTemplate template) async {
    final body = accountPayload(
      await _network.post<Object>(
        '/project/save-template/$_ws/',
        data: {
          ...template.toJson(),
          // A new one gets its id and key from the server.
          if (template.id.isEmpty) ...{'id': null, 'key': null},
        },
      ),
    );
    return ProjectTemplate.fromJson(jsonObject(body));
  }

  @override
  Future<void> deleteTemplate(String id) async => accountPayload(
    await _network.delete<Object>('/project/delete-template/${_e(id)}/'),
  );

  /// Drafts on this device belong to one person in one workspace.
  String get _key => 'project-drafts:${workspace?.id}:$me';

  List<ProjectDraft> _onDevice() {
    final raw = SharedPreferencesService.getString(key: _key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return [
        for (final d in jsonRows(jsonDecode(raw))) ?ProjectDraft.fromJson(d),
      ];
    } on FormatException {
      return const [];
    }
  }

  Future<void> _store(List<ProjectDraft> list) =>
      SharedPreferencesService.setString(
        key: _key,
        value: jsonEncode([for (final d in list) d.toDevice()]),
      );

  @override
  Future<List<ProjectDraft>> drafts() async {
    final local = _onDevice();
    List<ProjectDraft>? remote;
    try {
      final response = await _network.get<Object>('/project/list-drafts/$_ws/');
      remote = [
        for (final d in projectRows(accountPayload(response)))
          ?ProjectDraft.fromJson(d),
      ];
    } on AccountFailure catch (failure) {
      if (failure.type == NetworkFailureType.unauthorized) rethrow;
      // The ones on this device can still be finished.
    }
    return mergeDrafts(local, remote);
  }

  @override
  Future<bool> keepDraft(ProjectDraft draft) async {
    try {
      await _store([
        draft,
        for (final d in _onDevice())
          if (d.id != draft.id) d,
      ]);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> sendDraft(ProjectDraft draft) async {
    try {
      accountPayload(
        await _network.put<Object>(
          '/project/save-draft/$_ws/${_e(draft.id)}/',
          data: draft.toJson(),
        ),
      );
      await _store([
        for (final d in _onDevice())
          d.id == draft.id && d.updatedAt == draft.updatedAt
              ? d.copyWith(synced: draft.updatedAt)
              : d,
      ]);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> removeDraft(String id) async {
    await _store([
      for (final d in _onDevice())
        if (d.id != id) d,
    ]);
    try {
      accountPayload(
        await _network.delete<Object>('/project/delete-draft/$_ws/${_e(id)}/'),
      );
    } on AccountFailure {
      // It may never have reached the server.
    }
  }
}
