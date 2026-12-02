import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import 'open_notification.dart';
import '../data/live_notifications_repository.dart';
import '../domain/notification_filter.dart';

final notificationUnreadProvider = FutureProvider.autoDispose
    .family<int, String>((ref, workspace) {
      final accountId = ref.watch(
        accountSessionProvider.select((account) => account?.id),
      );
      if (accountId == null) return 0;
      return ref
          .watch(liveNotificationsRepositoryProvider)
          .unreadCount(workspace);
    });

final notificationTotalProvider = FutureProvider.autoDispose
    .family<int, (String, NotificationFilter)>((ref, key) {
      final accountId = ref.watch(
        accountSessionProvider.select((account) => account?.id),
      );
      if (accountId == null) return 0;
      final repository = ref.watch(liveNotificationsRepositoryProvider);
      return guardSession(ref, () => repository.total(key.$1, key.$2));
    }, retry: (_, _) => null);

typedef NotificationInbox = ({NotificationPage page, bool busy});

final liveNotificationsProvider = AsyncNotifierProvider.autoDispose
    .family<LiveNotifications, NotificationInbox, String>(
      LiveNotifications.new,
    );

class LiveNotifications extends AsyncNotifier<NotificationInbox> {
  LiveNotifications(this.workspaceId);

  final String workspaceId;
  bool _opening = false;
  NotificationFilter _filter = NotificationFilter.all;
  NotificationFilter get filter => _filter;
  bool get _busy => state.isLoading || (state.value?.busy ?? false);

  LiveNotificationsRepository get _repository =>
      ref.read(liveNotificationsRepositoryProvider);

  @override
  Future<NotificationInbox> build() async {
    final accountId = ref.watch(
      accountSessionProvider.select((account) => account?.id),
    );
    final NotificationPage page = accountId == null
        ? (items: const <LiveNotification>[], page: 1, hasMore: false)
        : await _read(1);
    return (page: page, busy: false);
  }

  Future<NotificationPage> _read(int page) => _withSession(
    () => _repository.list(workspaceId, filter: _filter, page: page),
  );

  Future<void> refresh() => _refresh(updateCounts: true);

  Future<void> _refresh({required bool updateCounts}) async {
    if (_busy) return;
    final previous = updateCounts ? state.value?.page : null;
    state = previous == null
        ? const AsyncLoading()
        : AsyncData((page: previous, busy: true));
    final result = await AsyncValue.guard(
      () async => (page: await _read(1), busy: false),
    );
    if (ref.mounted) {
      if (updateCounts) {
        ref.invalidate(notificationUnreadProvider(workspaceId));
        for (final filter in NotificationFilter.values) {
          if (!filter.unreadOnly) {
            ref.invalidate(notificationTotalProvider((workspaceId, filter)));
          }
        }
      }
      state = result;
    }
  }

  Future<void> loadMore() async {
    final current = state.value?.page;
    if (_busy || current == null || !current.hasMore) return;
    await _update(current, () async {
      final next = await _read(current.page + 1);
      final seen = current.items.map((item) => item.id).toSet();
      return (
        items: [
          ...current.items,
          ...next.items.where((item) => seen.add(item.id)),
        ],
        page: next.page,
        hasMore: next.hasMore,
      );
    });
  }

  Future<void> selectFilter(NotificationFilter filter) async {
    if (_busy || _filter == filter) return;
    _filter = filter;
    await _refresh(updateCounts: false);
  }

  Future<({String? path, AccountFailure? readFailure})?> open(
    LiveNotification item,
  ) async {
    if (_busy || _opening) return null;
    _opening = true;
    final session = ref.read(accountSessionProvider.notifier);
    final revision = session.revision;
    AccountFailure? readFailure;
    try {
      try {
        await markRead(item);
      } on AccountFailure catch (error) {
        readFailure = error;
      }
      if (!ref.mounted ||
          session.revision != revision ||
          ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
        return null;
      }
      final path = await resolveLiveNotification(ref, workspaceId, item);
      return (path: path, readFailure: readFailure);
    } finally {
      _opening = false;
    }
  }

  Future<void> markRead(LiveNotification item) => _mark(item);

  Future<void> markAllRead() => _mark(null);

  Future<void> _mark(LiveNotification? item) async {
    final current = state.value?.page;
    if (_busy || current == null || item?.isRead == true) return;
    await _update(current, () async {
      await _withSession(
        () => item == null
            ? _repository.markAllRead(workspaceId)
            : _repository.markRead(item.id),
      );
      if (!ref.mounted) return current;
      ref.invalidate(notificationUnreadProvider(workspaceId));

      final updated = (
        items: [
          for (final row in current.items)
            if (item == null || row.id == item.id) row.asRead() else row,
        ],
        page: current.page,
        hasMore: current.hasMore,
      );
      // Removing an unread item shifts the server's page boundaries.
      if (!_filter.unreadOnly) return updated;
      if (item == null) {
        return (items: const <LiveNotification>[], page: 1, hasMore: false);
      }
      try {
        return await _read(1);
      } catch (_) {
        if (ref.mounted) {
          state = AsyncData((
            page: (
              items: updated.items.where((item) => !item.isRead).toList(),
              page: 1,
              hasMore: false,
            ),
            busy: false,
          ));
        }
        rethrow;
      }
    });
  }

  Future<void> _update(
    NotificationPage previous,
    Future<NotificationPage> Function() operation,
  ) async {
    state = AsyncData((page: previous, busy: true));
    try {
      final value = await operation();
      if (ref.mounted) state = AsyncData((page: value, busy: false));
    } catch (_) {
      if (ref.mounted && state.value?.busy == true) {
        state = AsyncData((page: previous, busy: false));
      }
      rethrow;
    }
  }

  Future<T> _withSession<T>(Future<T> Function() operation) =>
      guardSession(ref, operation);
}
