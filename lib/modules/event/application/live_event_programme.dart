import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../data/event_repository.dart';
import '../domain/event_programme_item.dart';

enum EventProgrammeError implements Exception { title, time, duration, changed }

typedef EventProgrammeState = ({List<EventProgrammeItem> items, bool saving});

final liveEventProgrammeProvider = AsyncNotifierProvider.autoDispose
    .family<LiveEventProgramme, EventProgrammeState, String>(
      LiveEventProgramme.new,
      retry: (_, _) => null,
    );

class LiveEventProgramme extends AsyncNotifier<EventProgrammeState> {
  LiveEventProgramme(this.workspaceId);

  final String workspaceId;

  @override
  Future<EventProgrammeState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(eventRepositoryProvider);
    final items = await guardSession(
      ref,
      () => repo.loadProgramme(workspaceId),
    );
    return (items: items, saving: false);
  }

  Future<void> save(
    EventProgrammeDraft draft, {
    EventProgrammeItem? original,
  }) async {
    final title = draft.title.trim();
    if (title.isEmpty) throw EventProgrammeError.title;
    final start = _startTime(draft.start);
    final duration = int.tryParse(draft.duration.trim());
    if (duration == null || duration < 0) throw EventProgrammeError.duration;
    await _write((repo, latest) {
      if (original != null) _requireUnchangedItem(latest, original);
      return repo.saveProgrammeItem(workspaceId, {
        'id': ?original?.id,
        'title': title,
        'segment': draft.segment.name,
        'start': start,
        'duration_min': duration,
        'location': _optional(draft.location),
        'owner': _optional(draft.owner),
        'vendor_id': draft.vendorId,
        'notes': _optional(draft.notes),
        'public': draft.public,
        'status': (original?.status ?? EventProgrammeStatus.pending).name,
      });
    });
  }

  Future<void> remove(EventProgrammeItem item) => _write((repo, latest) {
    _requireUnchangedItem(latest, item);
    return repo.programmeAction(workspaceId, {
      'action': 'delete',
      'item_id': item.id,
    });
  });

  Future<void> move(EventProgrammeItem item, {required bool up}) =>
      _withUnchangedOrder((repo, items) {
        final index = items.indexOf(item);
        if (index < 0 || (up ? index == 0 : index == items.length - 1)) {
          throw EventProgrammeError.changed;
        }
        return repo.programmeAction(workspaceId, {
          'action': 'move',
          'item_id': item.id,
          'dir': up ? 'up' : 'down',
        });
      });

  Future<void> retime(String start) async {
    final clock = _startTime(start);
    await _withUnchangedOrder(
      (repo, items) => repo.programmeAction(workspaceId, {
        'action': 'retime',
        'start': clock,
      }),
    );
  }

  Future<void> setStatus(
    EventProgrammeItem item,
    EventProgrammeStatus status,
  ) => _withUnchangedOrder((repo, items) {
    _requireUnchangedItem(items, item);
    if (status == EventProgrammeStatus.live &&
        items
            .skip(items.indexOf(item) + 1)
            .any((later) => later.status == EventProgrammeStatus.live)) {
      throw EventProgrammeError.changed;
    }
    return _status(repo, item, status);
  });

  Future<void> startRun() => _withUnchangedOrder((repo, items) {
    final pending = items
        .where((item) => item.status == EventProgrammeStatus.pending)
        .firstOrNull;
    if (pending == null ||
        items.any((item) => item.status == EventProgrammeStatus.live)) {
      throw EventProgrammeError.changed;
    }
    return _status(repo, pending, EventProgrammeStatus.live);
  });

  Future<void> advanceRun(EventProgrammeItem live) =>
      _withUnchangedOrder((repo, items) {
        final index = items.indexOf(live);
        if (index < 0 || live.status != EventProgrammeStatus.live) {
          throw EventProgrammeError.changed;
        }
        final next = items
            .skip(index + 1)
            .where((item) => item.status == EventProgrammeStatus.pending)
            .firstOrNull;
        return next == null
            ? _status(repo, live, EventProgrammeStatus.done)
            : _status(repo, next, EventProgrammeStatus.live);
      });

  Future<List<EventProgrammeItem>> _status(
    EventRepository repo,
    EventProgrammeItem item,
    EventProgrammeStatus status,
  ) => repo.programmeAction(workspaceId, {
    'action': 'set_status',
    'item_id': item.id,
    'status': status.name,
  });

  Future<void> _withUnchangedOrder(
    Future<List<EventProgrammeItem>> Function(
      EventRepository,
      List<EventProgrammeItem>,
    )
    action,
  ) {
    final expected = state.asData?.value.items;
    return _write((repo, latest) {
      if (!listEquals(expected, latest)) throw EventProgrammeError.changed;
      return action(repo, latest);
    });
  }

  void _requireUnchangedItem(
    List<EventProgrammeItem> items,
    EventProgrammeItem item,
  ) {
    if (!items.contains(item)) throw EventProgrammeError.changed;
  }

  Future<void> _write(
    Future<List<EventProgrammeItem>> Function(
      EventRepository,
      List<EventProgrammeItem>,
    )
    action,
  ) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != 'event') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final repo = ref.read(eventRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((items: current.items, saving: true));
    bool stillActive() =>
        ref.mounted && ref.read(activeLiveWorkspaceProvider) == active;
    try {
      final latest = await guardSession(
        ref,
        () => repo.loadProgramme(workspaceId),
      );
      if (!stillActive()) {
        throw const AccountFailure(NetworkFailureType.forbidden);
      }
      final result = await guardSession(ref, () => action(repo, latest));
      if (stillActive()) {
        state = AsyncData((items: result, saving: false));
        ref.invalidate(liveHomeProvider(active));
      }
    } on Exception {
      if (stillActive()) {
        final refreshed = await AsyncValue.guard(
          () => guardSession(ref, () => repo.loadProgramme(workspaceId)),
        );
        if (stillActive()) {
          state = refreshed.whenData((items) => (items: items, saving: false));
          ref.invalidate(liveHomeProvider(active));
        }
      }
      rethrow;
    } finally {
      if (stillActive() && state.value?.saving == true) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}

String _startTime(String raw) {
  final start = raw.trim();
  if (eventProgrammeTime(start) == null) throw EventProgrammeError.time;
  return start.substring(0, 5);
}

String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
