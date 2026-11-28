import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'individual_space.dart';
import '../domain/client_stage.dart';

/// The person field used for time that isn't billed to a client.
const adminClient = 'Admin';

class TimeSummary {
  const TimeSummary({
    required this.entries,
    required this.clients,
    required this.byClient,
    required this.minutes,
    required this.billableMinutes,
    required this.rate,
  });

  /// This week's entries, newest first.
  final List<WorkspaceRecord> entries;

  /// Active clients the timer can bill to.
  final List<String> clients;

  /// Minutes per client this week, clients first and Admin last.
  final List<(String, int)> byClient;
  final int minutes, billableMinutes;

  /// Hourly rate in kobo.
  final int rate;
  int get billableValue => (billableMinutes * rate / 60).round();
}

/// This week's time, from the shared Individual space (null while loading).
final timeSummaryProvider = Provider.autoDispose.family<TimeSummary?, String>(
  (ref, id) => switch (ref.watch(individualSpaceProvider(id)).value) {
    final space? => timeSummaryOf(space),
    null => null,
  },
);

TimeSummary timeSummaryOf(LocalWorkspace space) {
  final now = DateTime.now();
  final weekStart = DateTime(
    now.year,
    now.month,
    now.day,
  ).subtract(Duration(days: now.weekday - 1));
  final entries =
      space
          .items(WorkspaceSection.time)
          .where((t) => t.date == null || !t.date!.isBefore(weekStart))
          .toList()
        ..sort(
          (a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)),
        );
  final clients = space
      .items(WorkspaceSection.clients)
      .where((c) => c.stage == 'active')
      .map((c) => c.title)
      .toList();
  final totals = <String, int>{for (final c in clients) c: 0};
  for (final e in entries) {
    final who = e.person.isEmpty ? adminClient : e.person;
    totals[who] = (totals[who] ?? 0) + e.duration;
  }
  final admin = totals.remove(adminClient);
  return TimeSummary(
    entries: entries,
    clients: clients,
    byClient: [
      for (final MapEntry(:key, :value) in totals.entries) (key, value),
      (adminClient, admin ?? 0),
    ],
    minutes: entries.fold(0, (s, e) => s + e.duration),
    billableMinutes: entries
        .where((e) => e.flagged)
        .fold(0, (s, e) => s + e.duration),
    rate: space.hourlyRate,
  );
}

final timeActionsProvider = Provider.autoDispose.family<TimeActions, String>(
  (ref, id) => TimeActions(ref, id),
);

/// What happened to a time change, for the screen's feedback.
enum TimeOutcome { saved, failed, unsupported, invalid }

/// A manual time entry. A null [client] is Admin time, never billable.
typedef TimeDraft = ({
  String title,
  String? client,
  int minutes,
  DateTime date,
  bool billable,
});

class TimeActions {
  TimeActions(this._ref, this.workspaceId);
  final Ref _ref;
  final String workspaceId;

  /// Flips an entry between billable and not. The server can't edit a
  /// logged entry, so live mode reports that instead.
  Future<TimeOutcome> toggleBillable(WorkspaceRecord entry) async {
    if (_ref.read(environmentProvider).isLive) return TimeOutcome.unsupported;
    try {
      await _ref
          .read(localWorkspacesProvider.notifier)
          .updateRecord(
            workspaceId,
            entry.id,
            (r) => r.copyWith(flagged: !r.flagged),
          );
      return TimeOutcome.saved;
    } catch (_) {
      return TimeOutcome.failed;
    }
  }

  IndividualSpace get _space =>
      _ref.read(individualSpaceProvider(workspaceId).notifier);

  /// Logs time by hand: up to 24 hours on a day that isn't in the future.
  Future<TimeOutcome> log(TimeDraft draft) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(draft.date.year, draft.date.month, draft.date.day);
    if (draft.title.trim().isEmpty ||
        draft.minutes <= 0 ||
        draft.minutes > 24 * 60 ||
        day.isAfter(today)) {
      return TimeOutcome.invalid;
    }
    try {
      await _space.add(
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.time,
          title: draft.title.trim(),
          person: draft.client ?? adminClient,
          duration: draft.minutes,
          date: day,
          flagged: draft.client != null && draft.billable,
        ),
      );
      return TimeOutcome.saved;
    } catch (_) {
      return TimeOutcome.failed;
    }
  }

  /// Deletes a logged entry.
  Future<TimeOutcome> remove(WorkspaceRecord entry) async {
    try {
      await _space.remove(entry);
      return TimeOutcome.saved;
    } catch (_) {
      return TimeOutcome.failed;
    }
  }
}
