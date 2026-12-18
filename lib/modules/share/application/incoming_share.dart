import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/share_target_service.dart';
import '../../files/domain/file_item.dart' show PickedFile;

export '../../../core/services/share_target_service.dart'
    show SharePayload, SharedFile;

/// The latest share from another app that hasn't reached a chat yet.
///
/// Shares that arrived before Flutter ran (a cold start, or the iOS share
/// extension) are collected at start and whenever the app comes back to
/// the front; the rest arrive as events while it runs.
final incomingShareProvider = NotifierProvider<IncomingShare, SharePayload?>(
  IncomingShare.new,
);

class IncomingShare extends Notifier<SharePayload?> {
  final _seen = <String>{};

  @override
  SharePayload? build() {
    final service = ref.watch(shareTargetServiceProvider);
    StreamSubscription<SharePayload>? events;
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_collect(service)),
    );
    ref.onDispose(() {
      lifecycle.dispose();
      unawaited(events?.cancel());
    });
    unawaited(() async {
      await _collect(service);
      // Without the native side there is nothing to listen to.
      if (!ref.mounted || !service.supported) return;
      events = service.shares.listen(_receive, onError: (Object _) {});
    }());
    return null;
  }

  Future<void> _collect(ShareTargetService service) async {
    final pending = await service.takePending();
    if (ref.mounted) pending.forEach(_receive);
  }

  void _receive(SharePayload share) {
    if (!_seen.add(share.id)) return;
    if (!share.hasContent && share.contactId == null) return;
    final previous = state;
    state = share;
    if (previous != null) {
      // A newer share replaces one that was never sent.
      unawaited(
        ref.read(shareTargetServiceProvider).discardFiles(previous.files),
      );
    }
  }

  /// The share has been handed to a chat, which now owns its files.
  void complete(String id) {
    if (state?.id == id) state = null;
  }

  /// Drops the share and deletes its cached files.
  Future<void> discard() async {
    final share = state;
    if (share == null) return;
    state = null;
    await ref.read(shareTargetServiceProvider).discardFiles(share.files);
  }
}

/// Shared text and files waiting in a chat's composer. [target] is the
/// conversation id, or a preview chat's name in local mode.
typedef ShareDraft = ({String target, String text, List<PickedFile> files});

final shareDraftProvider = NotifierProvider<ShareDrafts, ShareDraft?>(
  ShareDrafts.new,
);

class ShareDrafts extends Notifier<ShareDraft?> {
  @override
  ShareDraft? build() => null;

  void hand(String target, SharePayload share) => state = (
    target: target,
    text: share.text.trim(),
    files: [
      for (final file in share.files)
        (name: file.name, path: file.path, size: file.size),
    ],
  );

  /// The draft for [target], or null. It is cleared after the current
  /// frame, so the composer can take it while it builds.
  ShareDraft? take(String target) {
    final draft = state;
    if (draft == null || draft.target != target) return null;
    scheduleMicrotask(() {
      if (ref.mounted && identical(state, draft)) state = null;
    });
    return draft;
  }
}
