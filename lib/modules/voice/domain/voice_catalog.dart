import 'voice_command.dart';

typedef VoiceJson = Map<String, dynamic>;

/// One param of a destination or action, from the catalog's `params`.
class VoiceParam {
  const VoiceParam(this.type, {this.values = const [], this.required = false});

  factory VoiceParam.fromJson(VoiceJson json) => VoiceParam(
    json['type'] as String? ?? 'string',
    values: [...?(json['values'] as List?)?.whereType<String>()],
    required: json['required'] == true,
  );

  /// `string`, `integer`, `enum`, `date`, `time`, `person`, `person_list`,
  /// or a reference type such as `task` or `project`.
  final String type;
  final List<String> values;
  final bool required;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  /// [value] in this param's shape, or null when it doesn't fit.
  Object? accept(Object value) {
    String? text() => value is String && value.trim().isNotEmpty
        ? value.trim()
        : value is num
        ? '$value'
        : null;
    switch (type) {
      case 'enum':
        final v = text();
        return values.contains(v) ? v : null;
      case 'integer':
        return switch (value) {
          final int n => n,
          final num n when n == n.roundToDouble() => n.toInt(),
          final String s => int.tryParse(s.trim()),
          _ => null,
        };
      case 'date':
        final v = text();
        return v != null && _date.hasMatch(v) && DateTime.tryParse(v) != null
            ? v
            : null;
      case 'time':
        final v = text();
        return v != null && _time.hasMatch(v) ? v : null;
      case 'person_list':
        final names = switch (value) {
          final List list => [
            for (final n in list)
              if (n is String && n.trim().isNotEmpty) n.trim(),
          ],
          final String s => [
            for (final n in s.split(','))
              if (n.trim().isNotEmpty) n.trim(),
          ],
          _ => const <String>[],
        };
        return names.isEmpty ? null : names;
      default:
        return text();
    }
  }
}

/// Something a destination can do, or a global action such as `go_back`.
class VoiceAction {
  const VoiceAction(
    this.key, {
    this.params = const {},
    this.requiresConfirmation = false,
    this.examples = const [],
  });

  factory VoiceAction.fromJson(VoiceJson json) => VoiceAction(
    json['key'] as String,
    params: _params(json['params']),
    requiresConfirmation: json['requires_confirmation'] == true,
    examples: _strings(json['examples']),
  );

  final String key;
  final Map<String, VoiceParam> params;

  /// The action changes data, so the app asks before doing it.
  final bool requiresConfirmation;
  final List<String> examples;
}

/// A page the app can open from a voice request.
class VoiceDestination {
  const VoiceDestination({
    required this.key,
    required this.route,
    required this.title,
    this.query = const {},
    this.workspaceKinds = const {},
    this.liveWorkspaceKinds,
    this.live = true,
    this.params = const {},
    this.actions = const {},
    this.synonyms = const [],
    this.examples = const [],
  });

  factory VoiceDestination.fromJson(VoiceJson json) => VoiceDestination(
    key: json['key'] as String,
    route: json['route'] as String,
    title: json['title'] as String? ?? '',
    query: {
      for (final MapEntry(:key, :value)
          in ((json['query'] as Map?) ?? const {}).entries)
        '$key': '$value',
    },
    workspaceKinds: {..._strings(json['workspace_kinds'])},
    liveWorkspaceKinds: json['live_workspace_kinds'] is List
        ? {..._strings(json['live_workspace_kinds'])}
        : null,
    live: json['live'] != false,
    params: _params(json['params']),
    actions: {
      for (final a in (json['actions'] as List? ?? const []).cast<VoiceJson>())
        a['key'] as String: VoiceAction.fromJson(a),
    },
    synonyms: _strings(json['synonyms']),
    examples: _strings(json['examples']),
  );

  final String key;

  /// The app's route name, such as `newTask` or `workspacePlan`.
  final String route;

  /// Catalog copy for the model; not shown in the app.
  final String title;

  /// Query parameters the route needs, such as `{section: invoices}`.
  final Map<String, String> query;

  final Set<String> workspaceKinds;

  /// For workspace sections: the kinds whose section runs live.
  final Set<String>? liveWorkspaceKinds;
  final bool live;
  final Map<String, VoiceParam> params;
  final Map<String, VoiceAction> actions;
  final List<String> synonyms, examples;

  /// Whether this page exists for a [kind] workspace in this data mode.
  bool availableIn(String kind, {required bool live}) =>
      workspaceKinds.contains(kind) &&
      (!live || (this.live && (liveWorkspaceKinds?.contains(kind) ?? true)));
}

/// The app's copy of `voice_destinations.json`.
class VoiceCatalog {
  const VoiceCatalog({
    required this.destinations,
    this.globalActions = const {},
  });

  factory VoiceCatalog.fromJson(VoiceJson json) => VoiceCatalog(
    destinations: {
      for (final d in (json['destinations'] as List).cast<VoiceJson>())
        d['key'] as String: VoiceDestination.fromJson(d),
    },
    globalActions: {
      for (final a
          in (json['global_actions'] as List? ?? const []).cast<VoiceJson>())
        a['key'] as String: VoiceAction.fromJson(a),
    },
  );

  final Map<String, VoiceDestination> destinations;
  final Map<String, VoiceAction> globalActions;

  /// [command] reduced to what this catalog allows for a [kind] workspace.
  ///
  /// The backend already checks its answer; this keeps the app from opening
  /// anything its own copy doesn't know. An unknown destination becomes no
  /// match, an unknown action only opens the page, and params that don't fit
  /// are dropped. An action missing a required param only opens the page.
  VoiceCommand check(VoiceCommand command, {String? kind, bool live = true}) {
    if (!command.matched) return command;
    final unmatched = VoiceCommand.unmatched(
      clarify: command.clarify,
      reply: command.reply,
    );
    final key = command.destination;
    if (key == null) {
      final global = globalActions[command.action];
      if (global == null) return unmatched;
      return command.copyWith(params: _fit(command.params, global.params));
    }
    final destination = destinations[key];
    if (destination == null ||
        (kind != null && !destination.availableIn(kind, live: live))) {
      return unmatched;
    }
    final action = destination.actions[command.action];
    final params = _fit(command.params, {
      ...destination.params,
      ...?action?.params,
    });
    final complete =
        action != null &&
        action.params.entries.every(
          (p) => !p.value.required || params.containsKey(p.key),
        );
    return complete
        ? command.copyWith(params: params)
        : command.copyWith(clearAction: true, params: params);
  }

  static Map<String, Object> _fit(
    Map<String, Object> params,
    Map<String, VoiceParam> allowed,
  ) => {
    for (final MapEntry(:key, :value) in params.entries)
      key: ?allowed[key]?.accept(value),
  };
}

Map<String, VoiceParam> _params(Object? json) => {
  for (final MapEntry(:key, :value) in ((json as Map?) ?? const {}).entries)
    if (value is Map)
      '$key': VoiceParam.fromJson(value.cast<String, dynamic>()),
};

List<String> _strings(Object? json) => [
  ...?(json as List?)?.whereType<String>(),
];
