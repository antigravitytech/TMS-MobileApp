import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/router_config.dart';
import '../../../router/tms_routes.dart';
import '../../authentication/application/account_session.dart';
import '../../chat/application/chat_shortcuts.dart';
import '../../home/application/live_home.dart';
import '../application/incoming_share.dart';
import '../application/share_flow.dart';

/// The URL scheme the iOS share extension opens the app with. The link only
/// brings the app forward; the share itself comes through the App Group.
const shareLinkScheme = 'sabipipu';

/// Keeps the router from treating the share link as a page: an empty path
/// would otherwise open the splash screen.
DeepLink ignoreShareLinks(PlatformDeepLink link) =>
    link.uri.scheme != shareLinkScheme
    ? link
    : link.initial
    ? DeepLink.defaultPath
    : DeepLink.none;

/// The live conversation screen for [conversationId].
String shareConversationPath(String workspaceId, String conversationId) => Uri(
  path: TmsRoute.conversation.path,
  queryParameters: {'conversation': conversationId, 'workspace': workspaceId},
).toString();

/// Opens shares from other apps once someone is signed in and past the
/// opening screens: straight into the chat picked in the share sheet, or
/// into "Send to" to choose one. Shares that arrive earlier wait.
class ShareTargetListener extends ConsumerStatefulWidget {
  const ShareTargetListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ShareTargetListener> createState() =>
      _ShareTargetListenerState();
}

class _ShareTargetListenerState extends ConsumerState<ShareTargetListener> {
  late final AppRouter _router = ref.read(routerConfigProvider);

  /// A share is being resolved or its screen pushed.
  bool _busy = false;

  /// Screens before the app proper, where a share keeps waiting.
  static final _waiting = {
    for (final route in const [
      TmsRoute.splash,
      TmsRoute.welcome,
      TmsRoute.setup,
      TmsRoute.personalize,
      TmsRoute.building,
      TmsRoute.signIn,
      TmsRoute.forgotPassword,
      TmsRoute.resetPassword,
      TmsRoute.verifyEmail,
      TmsRoute.confirmEmailChange,
      TmsRoute.unsubscribe,
      TmsRoute.oauthCallback,
      TmsRoute.profileSetup,
      TmsRoute.businessReady,
      TmsRoute.publicPass,
      // "Send to" shows the newest share itself.
      TmsRoute.shareTarget,
    ])
      route.name,
  };

  @override
  void initState() {
    super.initState();
    _router.addListener(_dispatch);
    WidgetsBinding.instance.addPostFrameCallback((_) => _dispatch());
  }

  @override
  void dispose() {
    _router.removeListener(_dispatch);
    super.dispose();
  }

  bool get _ready {
    if (_router.stack.isEmpty || _waiting.contains(_router.topRoute.name)) {
      return false;
    }
    if (!ref.read(environmentProvider).isLive) return true;
    return ref.read(accountSessionProvider) != null &&
        ref.read(activeLiveWorkspaceProvider) != null;
  }

  Future<void> _dispatch() async {
    if (!mounted || _busy) return;
    final share = ref.read(incomingShareProvider);
    if (share == null || !_ready) return;
    _busy = true;
    try {
      final flow = ref.read(shareFlowProvider);
      final destination = await flow.resolve(share);
      if (!mounted ||
          ref.read(incomingShareProvider)?.id != share.id ||
          !_ready) {
        return;
      }
      switch (destination) {
        case ShareToConversation(:final workspaceId, :final conversationId):
          flow.deliver(share, conversationId);
          unawaited(
            _router.pushPath(
              shareConversationPath(workspaceId, conversationId),
            ),
          );
        case ShareToPicker():
          unawaited(_router.pushPath(TmsRoute.shareTarget.path));
      }
    } finally {
      // The push lands before the next frame; until then another share
      // event must not push a second screen. A share still waiting then,
      // such as one whose "Send to" was replaced by a sign-in, goes again.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          _busy = false;
          unawaited(_dispatch());
        })
        ..ensureVisualUpdate();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the share sheet's chats in step with sign-in and sign-out.
    ref.watch(chatShortcutsProvider);
    ref.listen(incomingShareProvider, (_, _) => _dispatch());
    if (ref.watch(environmentProvider).isLive) {
      ref.listen(accountSessionProvider, (_, _) => _dispatch());
      ref.listen(activeLiveWorkspaceProvider, (_, _) => _dispatch());
    }
    return widget.child;
  }
}
