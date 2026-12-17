import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Values a voice request leaves for the page it opens, such as a new
/// task's title or a message to send. [route] is the route's name.
typedef VoiceHandoff = ({
  String route,
  String? action,
  Map<String, Object> params,
  DateTime at,
});

/// The handoff waiting for its page. The page takes it once when it opens;
/// one its page never took expires, so it can't fill a form opened later.
final voiceHandoffProvider = NotifierProvider<VoiceHandoffs, VoiceHandoff?>(
  VoiceHandoffs.new,
);

class VoiceHandoffs extends Notifier<VoiceHandoff?> {
  @override
  VoiceHandoff? build() => null;

  void hand(
    String route, {
    String? action,
    Map<String, Object> params = const {},
  }) => state = (
    route: route,
    action: action,
    params: params,
    at: DateTime.now(),
  );

  static const lifetime = Duration(minutes: 1);

  /// The handoff for [route], or null. It is cleared after the current
  /// frame, so a page can take it while it builds.
  VoiceHandoff? take(String route) {
    final handoff = state;
    if (handoff == null ||
        handoff.route != route ||
        DateTime.now().difference(handoff.at) > lifetime) {
      return null;
    }
    scheduleMicrotask(() {
      if (ref.mounted && identical(state, handoff)) state = null;
    });
    return handoff;
  }
}
