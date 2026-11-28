import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../visitors/data/visitors_repository.dart';
import '../../visitors/domain/visit_pass.dart';

enum GatePassInputError implements Exception { name, party, desk }

/// Gate passes for the open Estate. [desk] is true for the gate desk
/// (front desk), which sees every pass for today; residents see their own.
typedef EstateGateState = ({
  List<VisitPass> passes,
  List<VisitorDesk> desks,
  bool desk,
});

final estateGateProvider = AsyncNotifierProvider.autoDispose
    .family<EstateGate, EstateGateState, String>(
      EstateGate.new,
      retry: (_, _) => null,
    );

class EstateGate extends AsyncNotifier<EstateGateState> {
  EstateGate(this.workspaceId);

  final String workspaceId;

  VisitorsRepository get _repository => ref.read(visitorsRepositoryProvider);

  @override
  Future<EstateGateState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repository = ref.watch(visitorsRepositoryProvider);
    if (repository.polling case final every?) {
      final timer = Timer.periodic(every, (_) => _poll());
      ref.onDispose(timer.cancel);
    }
    final desks = await guardSession(ref, repository.desks);
    final (passes, desk) = await guardSession(ref, () => _load(repository));
    return (passes: passes, desks: desks, desk: desk);
  }

  /// Every pass for today when the server lets us work the desk; otherwise
  /// my own passes. A 403 on the desk list means "not the front desk".
  Future<(List<VisitPass>, bool)> _load(VisitorsRepository repository) async {
    try {
      return (await repository.passes(desk: true), true);
    } on VisitorRefused {
      return (await repository.passes(), false);
    } on AccountFailure catch (failure) {
      if (failure.type != NetworkFailureType.forbidden) rethrow;
      return (await repository.passes(), false);
    }
  }

  Future<void> _poll() async {
    final current = state.value;
    if (current == null || state.isLoading) return;
    try {
      final passes = await _repository.passes(desk: current.desk);
      if (ref.mounted && state.value != null) {
        state = AsyncData((
          passes: passes,
          desks: current.desks,
          desk: current.desk,
        ));
      }
    } catch (_) {
      // The next poll tries again.
    }
  }

  /// Invites a guest to [deskId]; residents use this for expected visitors.
  Future<VisitPass> invite({
    required String name,
    required DateTime day,
    required String purpose,
    required String? deskId,
    int partySize = 1,
  }) => _create(name, day, purpose, deskId, partySize, walkIn: false);

  /// Lets in a guest who arrived without a pass (gate desk only).
  Future<VisitPass> walkIn({
    required String name,
    required String purpose,
    required String? deskId,
    int partySize = 1,
  }) {
    final now = DateTime.now();
    return _create(
      name,
      DateTime(now.year, now.month, now.day),
      purpose,
      deskId,
      partySize,
      walkIn: true,
    );
  }

  Future<VisitPass> _create(
    String input,
    DateTime day,
    String purpose,
    String? deskId,
    int partySize, {
    required bool walkIn,
  }) async {
    final name = input.trim();
    if (name.length < 2 || name.length > 80) throw GatePassInputError.name;
    if (partySize < 1 || partySize > 50) throw GatePassInputError.party;
    final desks = state.value?.desks ?? const [];
    if (deskId != null && !desks.any((d) => d.id == deskId)) {
      throw GatePassInputError.desk;
    }
    final pass = await guardSession(
      ref,
      () => _repository.invite(
        (name: name, day: day, purpose: purpose.trim()),
        deskId: deskId,
        walkIn: walkIn,
        partySize: partySize,
      ),
    );
    _merge(pass);
    return pass;
  }

  /// Looks up the code a guest shows at the gate.
  Future<VisitPass> find(String code) async {
    final pass = await guardSession(ref, () => _repository.findPass(code));
    _merge(pass);
    return pass;
  }

  Future<VisitPass> answer(VisitPass pass, GuestAnswer answer) async {
    final updated = await guardSession(
      ref,
      () => _repository.answer(pass, answer),
    );
    _merge(updated);
    return updated;
  }

  Future<VisitPass> act(VisitPass pass, PassAction action) async {
    final updated = await guardSession(
      ref,
      () => _repository.act(pass, action),
    );
    _merge(updated);
    return updated;
  }

  void _merge(VisitPass pass) {
    final current = state.value;
    if (!ref.mounted || current == null) return;
    final known = current.passes.any((p) => p.id == pass.id);
    state = AsyncData((
      passes: [
        if (!known) pass,
        for (final p in current.passes) p.id == pass.id ? pass : p,
      ],
      desks: current.desks,
      desk: current.desk,
    ));
  }
}
