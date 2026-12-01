import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/visitors_repository.dart';
import '../domain/visit_pass.dart';

/// My guests, refreshed on the repository's interval. Inviting and
/// answering update the list with the server's copy.
final visitorsProvider =
    AsyncNotifierProvider.autoDispose<VisitorsController, List<VisitPass>>(
      VisitorsController.new,
      retry: (_, _) => null,
    );

class VisitorsController extends AsyncNotifier<List<VisitPass>> {
  VisitorsRepository get _repository => ref.read(visitorsRepositoryProvider);

  @override
  Future<List<VisitPass>> build() async {
    final repository = ref.watch(visitorsRepositoryProvider);
    if (repository.polling case final every?) {
      final timer = Timer.periodic(every, (_) => _poll());
      ref.onDispose(timer.cancel);
    }
    return guardSession(ref, repository.passes);
  }

  Future<void> _poll() async {
    if (state.isLoading) return;
    try {
      final passes = await _repository.passes();
      if (ref.mounted) state = AsyncData(passes);
    } catch (_) {
      // The next poll tries again.
    }
  }

  Future<VisitPass> invite(
    GuestInvite invite, {
    String? phone,
    String? deskId,
    int partySize = 1,
  }) async {
    final pass = await guardSession(
      ref,
      () => _repository.invite(
        invite,
        phone: phone,
        deskId: deskId,
        partySize: partySize,
      ),
    );
    if (ref.mounted) state = AsyncData([pass, ...?state.value]);
    return pass;
  }

  Future<void> act(VisitPass pass, PassAction action) async {
    final updated = await guardSession(
      ref,
      () => _repository.act(pass, action),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final p in state.value ?? const <VisitPass>[])
        p.id == updated.id ? updated : p,
    ]);
  }

  Future<void> answer(
    VisitPass pass,
    GuestAnswer answer, {
    int minutes = 10,
    String note = '',
  }) async {
    final updated = await guardSession(
      ref,
      () => _repository.answer(pass, answer, minutes: minutes, note: note),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final p in state.value ?? const <VisitPass>[])
        p.id == updated.id ? updated : p,
    ]);
  }
}

/// Every pass for today, for the front desk. Desk steps update the list and
/// my guests.
final frontDeskProvider =
    AsyncNotifierProvider.autoDispose<FrontDeskController, List<VisitPass>>(
      FrontDeskController.new,
      retry: (_, _) => null,
    );

class FrontDeskController extends AsyncNotifier<List<VisitPass>> {
  VisitorsRepository get _repository => ref.read(visitorsRepositoryProvider);

  @override
  Future<List<VisitPass>> build() async {
    final repository = ref.watch(visitorsRepositoryProvider);
    if (repository.polling case final every?) {
      final timer = Timer.periodic(every, (_) => _poll());
      ref.onDispose(timer.cancel);
    }
    return guardSession(ref, () => repository.passes(desk: true));
  }

  Future<void> _poll() async {
    if (state.isLoading) return;
    try {
      final passes = await _repository.passes(desk: true);
      if (ref.mounted) state = AsyncData(passes);
    } catch (_) {
      // The next poll tries again.
    }
  }

  void _put(VisitPass pass) {
    final list = state.value ?? const <VisitPass>[];
    state = AsyncData(
      list.any((p) => p.id == pass.id)
          ? [for (final p in list) p.id == pass.id ? pass : p]
          : [pass, ...list],
    );
    ref.invalidate(visitorsProvider);
  }

  /// The pass with [code], also added to the list when it wasn't there.
  Future<VisitPass> find(String code) async {
    final parts = Uri.tryParse(code.trim())?.pathSegments;
    final value =
        parts != null && parts.length >= 2 && parts[parts.length - 2] == 'pass'
        ? parts.last
        : code.trim();
    final pass = await guardSession(ref, () => _repository.findPass(value));
    if (ref.mounted) _put(pass);
    return pass;
  }

  Future<VisitPass> act(VisitPass pass, PassAction action) async {
    final updated = await guardSession(
      ref,
      () => _repository.act(pass, action),
    );
    if (ref.mounted) _put(updated);
    return updated;
  }

  /// A guest without a code: makes a pass for today and tells the desk.
  Future<VisitPass> walkIn(
    GuestInvite invite, {
    String? deskId,
    int partySize = 1,
    String? phone,
    String? hostId,
  }) async {
    final pass = await guardSession(
      ref,
      () => _repository.invite(
        invite,
        deskId: deskId,
        walkIn: true,
        phone: phone,
        hostId: hostId,
        partySize: partySize,
      ),
    );
    if (ref.mounted) _put(pass);
    return pass;
  }
}

/// The workspace's desks, for walk-ins.
final visitorDesksProvider = FutureProvider.autoDispose<List<VisitorDesk>>(
  (ref) => guardSession(ref, ref.watch(visitorsRepositoryProvider).desks),
  retry: (_, _) => null,
);
