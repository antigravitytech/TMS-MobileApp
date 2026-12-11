import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../data/church_repository.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../domain/church_care.dart';
import '../domain/church_giving.dart';
import '../domain/church_service.dart';

part 'church_care_actions.dart';

enum ChurchInputError implements Exception {
  title,
  time,
  role,
  person,
  count,
  changed,
  amount,
  fund,
  builtinFund,
  pledger,
  text,
  name,
}

typedef ChurchServicesState = ({ChurchSnapshot snapshot, bool saving});

/// Active members for the roster picker.
final churchMembersProvider = FutureProvider.autoDispose
    .family<List<({String id, String name})>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(churchRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

final churchServicesProvider = AsyncNotifierProvider.autoDispose
    .family<ChurchSpace, ChurchServicesState, String>(
      ChurchSpace.new,
      retry: (_, _) => null,
    );

/// Live Church services, rosters and attendance.
class ChurchSpace extends AsyncNotifier<ChurchServicesState> {
  ChurchSpace(this.workspaceId);

  final String workspaceId;

  @override
  Future<ChurchServicesState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(churchRepositoryProvider);
    final snapshot = await guardSession(ref, () => repo.load(workspaceId));
    return (snapshot: snapshot, saving: false);
  }

  /// Creates or edits a service. [time] is `HH:mm` or empty.
  Future<void> saveService({
    String? id,
    required String title,
    required DateTime date,
    required String time,
    String venue = '',
    String minister = '',
    String theme = '',
    String scripture = '',
  }) async {
    final name = title.trim();
    if (name.isEmpty) throw ChurchInputError.title;
    final clock = time.trim();
    if (clock.isNotEmpty &&
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(clock)) {
      throw ChurchInputError.time;
    }
    final draft = (
      id: id,
      title: name,
      date: DateTime(date.year, date.month, date.day),
      time: clock.isEmpty ? null : clock,
      venue: venue.trim(),
      minister: minister.trim(),
      theme: theme.trim(),
      scripture: scripture.trim(),
    );
    if (id == null) {
      await _write((repo) => repo.saveService(workspaceId, draft));
    } else {
      await _withLatest((repo, latest) {
        _service(latest, id);
        return repo.saveService(workspaceId, draft);
      });
    }
  }

  Future<void> deleteService(ChurchService quote) =>
      _withLatest((repo, latest) {
        final current = _service(latest, quote.id);
        if (current.title != quote.title) throw ChurchInputError.changed;
        return repo.deleteService(workspaceId, quote.id);
      });

  /// Replaces the roster; each slot needs a role and a member or a name.
  Future<void> setRoster(String serviceId, List<RosterSlot> roster) async {
    final slots = [
      for (final slot in roster)
        (
          role: slot.role.trim(),
          personId: slot.personId,
          name: slot.name.trim(),
        ),
    ];
    if (slots.any((slot) => slot.role.isEmpty)) throw ChurchInputError.role;
    if (slots.any((slot) => slot.personId == null && slot.name.isEmpty)) {
      throw ChurchInputError.person;
    }
    await _withLatest((repo, latest) {
      _service(latest, serviceId);
      return repo.setRoster(workspaceId, serviceId, slots);
    });
  }

  /// Records head counts per group. A missing `firstTimers` count keeps
  /// the one already recorded.
  Future<void> recordAttendance(
    String serviceId,
    Map<String, int> counts,
  ) async {
    if (counts.values.any((n) => n < 0 || n > 100000)) {
      throw ChurchInputError.count;
    }
    await _withLatest((repo, latest) {
      final service = _service(latest, serviceId);
      return repo.recordAttendance(workspaceId, serviceId, (
        men: counts['men'] ?? 0,
        women: counts['women'] ?? 0,
        children: counts['children'] ?? 0,
        online: counts['online'] ?? 0,
        firstTimers:
            counts['firstTimers'] ?? service.attendance?.firstTimers ?? 0,
      ));
    });
  }

  /// Records a gift to [fundId] on [date] (today when null). A gift with
  /// neither [memberId] nor [giver] is anonymous.
  Future<void> recordGift({
    required String fundId,
    required String amount,
    required String method,
    String giver = '',
    String? memberId,
    DateTime? date,
    String note = '',
  }) async {
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw ChurchInputError.amount;
    if (!churchGiftMethods.contains(method)) throw ChurchInputError.changed;
    final funds = state.value?.snapshot.funds ?? const <ChurchFund>[];
    if (!funds.any((fund) => fund.id == fundId)) throw ChurchInputError.fund;
    final day = date ?? DateTime.now();
    await _write(
      (repo) => repo.recordGiving(
        workspaceId,
        fundId: fundId,
        kobo: kobo,
        method: method,
        date: DateTime(day.year, day.month, day.day),
        name: memberId == null ? giver.trim() : '',
        memberId: memberId,
        note: note.trim(),
      ),
    );
  }

  /// Creates a fund, or renames and retargets [existing] keeping its kind.
  Future<void> saveFund({
    ChurchFund? existing,
    required String name,
    String? kind,
    String target = '',
    String description = '',
    DateTime? deadline,
  }) async {
    final title = name.trim();
    if (title.isEmpty) throw ChurchInputError.fund;
    final kobo = target.trim().isEmpty ? 0 : parseWorkspaceAmount(target);
    if (kobo == null || kobo < 0) throw ChurchInputError.amount;
    // Built-in funds keep their kind; others take the one picked.
    final draft = (
      id: existing?.id,
      name: title,
      kind: existing?.builtin == true
          ? existing!.kind
          : kind ?? existing?.kind ?? 'project',
      target: kobo,
      description: description.trim(),
      deadline: deadline,
    );
    if (existing == null) {
      await _write((repo) => repo.saveFund(workspaceId, draft));
    } else {
      await _withLatest((repo, latest) {
        _fund(latest, existing.id);
        return repo.saveFund(workspaceId, draft);
      });
    }
  }

  Future<void> deleteFund(ChurchFund fund) async {
    if (fund.builtin) throw ChurchInputError.builtinFund;
    await _withLatest((repo, latest) {
      final current = _fund(latest, fund.id);
      if (current.name != fund.name) throw ChurchInputError.changed;
      return repo.deleteFund(workspaceId, fund.id);
    });
  }

  /// Adds a pledge for linked members, or a named person who isn't on the
  /// app.
  Future<void> addPledge({
    required String fundId,
    required String name,
    required String amount,
    List<String> memberIds = const [],
    DateTime? due,
  }) async {
    final who = name.trim();
    if (who.isEmpty && memberIds.isEmpty) throw ChurchInputError.pledger;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw ChurchInputError.amount;
    await _withLatest((repo, latest) {
      _fund(latest, fundId);
      return repo.addPledge(
        workspaceId,
        fundId: fundId,
        memberIds: memberIds,
        name: who,
        kobo: kobo,
        due: due,
      );
    });
  }

  /// Pays [kobo] towards [quote] if its balance is unchanged on the server.
  Future<void> payPledge(ChurchPledge quote, int kobo) => _withLatest((
    repo,
    latest,
  ) {
    final current = latest.pledges.where((p) => p.id == quote.id).firstOrNull;
    if (current == null ||
        current.paid != quote.paid ||
        current.amount != quote.amount ||
        kobo <= 0 ||
        kobo > current.outstanding) {
      throw ChurchInputError.changed;
    }
    return repo.payPledge(workspaceId, quote.id, kobo);
  });

  ChurchFund _fund(ChurchSnapshot latest, String id) =>
      latest.funds.where((f) => f.id == id).firstOrNull ??
      (throw ChurchInputError.changed);

  ChurchService _service(ChurchSnapshot latest, String id) =>
      latest.services.where((s) => s.id == id).firstOrNull ??
      (throw ChurchInputError.changed);

  /// Reloads, then runs [action] against the latest snapshot; a failure
  /// refreshes the screen so the user sees what changed.
  Future<void> _withLatest(
    Future<ChurchSnapshot> Function(ChurchRepository, ChurchSnapshot) action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return action(repo, latest);
  }, reconcileOnFailure: true);

  Future<void> _write(
    Future<ChurchSnapshot> Function(ChurchRepository) action, {
    bool reconcileOnFailure = false,
  }) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != 'church') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }

    final repo = ref.read(churchRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((snapshot: current.snapshot, saving: true));
    bool stillActive() =>
        ref.mounted && ref.read(activeLiveWorkspaceProvider) == active;
    try {
      final result = await guardSession(ref, () => action(repo));
      if (stillActive()) {
        state = AsyncData((snapshot: result, saving: false));
        ref.invalidate(liveHomeProvider(active));
      }
    } on Exception {
      if (reconcileOnFailure && stillActive()) {
        ref.invalidate(liveHomeProvider(active));
        final refreshed = await AsyncValue.guard(
          () => guardSession(ref, () => repo.load(workspaceId)),
        );
        if (stillActive()) {
          state = refreshed.whenData(
            (snapshot) => (snapshot: snapshot, saving: false),
          );
        }
      }
      rethrow;
    } finally {
      if (ref.mounted &&
          state.value?.saving == true &&
          identical(
            state.value?.snapshot.services,
            current.snapshot.services,
          )) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}
