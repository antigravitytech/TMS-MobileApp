import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../chat/application/chat_shortcuts.dart';
import '../../chat/data/chat_repository.dart';
import '../../home/application/live_home.dart';
import 'incoming_share.dart';

/// Where a share opens.
sealed class ShareDestination {
  const ShareDestination();
}

/// The chat the person picked in the share sheet.
class ShareToConversation extends ShareDestination {
  const ShareToConversation({
    required this.workspaceId,
    required this.conversationId,
  });
  final String workspaceId, conversationId;
}

/// No chat was picked, or it can't be opened: choose one in the app.
class ShareToPicker extends ShareDestination {
  const ShareToPicker();
}

final shareFlowProvider = Provider<ShareFlow>(ShareFlow.new);

class ShareFlow {
  ShareFlow(this._ref);
  final Ref _ref;

  /// Opens the chat behind a tapped share-sheet person when it still
  /// exists in one of my workspaces, switching to that workspace first.
  /// A chat that's gone leaves the share sheet.
  Future<ShareDestination> resolve(SharePayload share) async {
    final contact = share.contactId;
    final target = contact == null ? null : ChatShortcuts.parse(contact);
    if (target == null || !_ref.read(environmentProvider).isLive) {
      return const ShareToPicker();
    }
    // Shares open once a workspace is active, so the list has loaded.
    final workspaces =
        _ref.read(accountWorkspacesProvider).value ??
        const <AccountWorkspace>[];
    final workspace = workspaces
        .where((w) => w.id == target.workspaceId && w.approval == 'approved')
        .firstOrNull;
    final shortcuts = _ref.read(chatShortcutsProvider);
    if (workspace == null) {
      unawaited(shortcuts.forgetShortcut(contact!));
      return const ShareToPicker();
    }
    if (_ref.read(activeLiveWorkspaceProvider)?.id != workspace.id) {
      _ref.read(liveWorkspaceSelectionProvider.notifier).select(workspace);
    }
    try {
      final row = await guardSession(
        _ref,
        () => _ref
            .read(chatRepositoryProvider)
            .conversation(target.conversationId, workspaceId: workspace.id),
      );
      if (!ChatShortcuts.shareable(row)) {
        unawaited(shortcuts.forgetShortcut(contact!));
        return const ShareToPicker();
      }
    } on AccountFailure catch (error) {
      if (const {
        NetworkFailureType.notFound,
        NetworkFailureType.forbidden,
        NetworkFailureType.invalidResponse,
      }.contains(error.type)) {
        unawaited(shortcuts.forgetShortcut(contact!));
      }
      return const ShareToPicker();
    } catch (_) {
      return const ShareToPicker();
    }
    return ShareToConversation(
      workspaceId: workspace.id,
      conversationId: target.conversationId,
    );
  }

  /// Puts the share in [target]'s composer. [target] is a conversation id,
  /// or a preview chat's name in local mode.
  void deliver(SharePayload share, String target) {
    _ref.read(shareDraftProvider.notifier).hand(target, share);
    _ref.read(incomingShareProvider.notifier).complete(share.id);
  }
}
