import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/family_plans_repository.dart';
import '../domain/family_plan.dart';

final familyPlanControllerProvider = ChangeNotifierProvider.autoDispose
    .family<FamilyPlanController, String>((ref, id) {
      final controller = FamilyPlanController(
        id,
        ref.watch(familyPlansRepositoryProvider),
        ref,
      );
      unawaited(Future.microtask(controller.refresh));
      return controller;
    });

class FamilyPlanController extends ChangeNotifier {
  FamilyPlanController(this.workspaceId, this._repository, this._ref);
  final String workspaceId;
  final FamilyPlansRepository _repository;
  final Ref _ref;

  bool busy = false;
  bool _disposed = false;
  FamilyPlans? _data;
  Object? loadError;

  List<FamilyPlan> get plans => _data?.plans ?? [];
  List<PlanMember> get people => _data?.members ?? [];
  PendingPlan? get pending => _data?.pending;
  bool get loading => _data == null && loadError == null;
  bool get canOpenBuilder =>
      _data != null && loadError == null && pending == null && !busy;
  bool get isLive => _repository.isLive;

  /// My member id in live mode; the preview has none.
  String? get accountId => _repository.accountId;

  /// Live plans need someone besides me among [people] to review my steps.
  bool needsReviewer(Iterable<String> people) =>
      isLive && !people.any((id) => id != accountId);

  Future<void> refresh() async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    try {
      await _load();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _load() async {
    try {
      final data = await guardSession(
        _ref,
        () => _repository.load(workspaceId),
      );
      if (_disposed) return;
      _data = data;
      loadError = null;
    } catch (error) {
      if (!_disposed) loadError = error;
    }
  }

  /// Creates [draft]; returns the failure, or null once it's saved.
  Future<Object?> create(PlanDraft draft) async {
    if (!canOpenBuilder) {
      return const AccountFailure(NetworkFailureType.conflict);
    }
    final people = {
      for (final m in draft.members) m.id,
      for (final s in draft.steps) ?s.owner,
    };
    if (needsReviewer(people)) return const PlanNeedsReviewer();
    if (draft.steps.isEmpty || draft.title.trim().length < 2) {
      return const AccountFailure(NetworkFailureType.validation);
    }
    return _write(
      () => _repository.create(workspaceId, draft),
      refreshOnFailure: isLive,
    );
  }

  Future<Object?> resume(PendingPlan pending) => _write(
    () => _repository.resume(workspaceId, pending),
    refreshOnFailure: true,
  );

  Future<Object?> act(FamilyPlan plan, FamilyPlanStep step) => _write(() async {
    final updated = await _repository.act(workspaceId, plan, step);
    if (_disposed) return;
    final data = _data!;
    final completed =
        plan.completed + (updated.done ? 1 : 0) - (step.done ? 1 : 0);
    _data = (
      plans: [
        for (final existing in data.plans)
          if (existing.id != plan.id)
            existing
          else
            FamilyPlan(
              id: plan.id,
              title: plan.title,
              steps: [
                for (final previous in plan.steps)
                  if (previous.id == step.id) updated else previous,
              ],
              completed: completed,
              total: plan.total,
              progress: plan.total == 0
                  ? 0
                  : (completed / plan.total).clamp(0.0, 1.0),
            ),
      ],
      members: data.members,
      pending: data.pending,
    );
  });

  Future<Object?> _write(
    Future<void> Function() write, {
    bool refreshOnFailure = false,
  }) async {
    if (busy || _disposed) {
      return const AccountFailure(NetworkFailureType.conflict);
    }
    busy = true;
    notifyListeners();
    try {
      await guardSession(_ref, write);
      if (!_disposed) await _load();
      return null;
    } catch (error) {
      if (refreshOnFailure && !_disposed) await _load();
      return error;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
