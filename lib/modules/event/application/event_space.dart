import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/event_repository.dart';
import 'event_controller.dart';

part 'event_seating_actions.dart';

enum EventInputError implements Exception {
  name,
  capacity,
  budget,
  time,
  guests,
  rsvp,
  changed,
  tableName,
  tableSeats,
  tablePosition,
  tableFull,
  tableOccupied,

  /// A guest without a name, seats outside 1 to 100 or a malformed email.
  guestName,
  guestSeats,
  guestEmail,
}

/// One guest's invitation, as the web's Add a guest form collects it.
typedef EventGuestDraft = ({
  String name,
  String phone,
  String email,
  String? group,
  int seats,
  String? meal,
  String? tableId,
  String dietary,
  String note,
  bool vip,
});

typedef EventSpaceState = ({EventSnapshot snapshot, bool saving});

final eventSpaceProvider = AsyncNotifierProvider.autoDispose
    .family<EventSpace, EventSpaceState, String>(
      EventSpace.new,
      retry: (_, _) => null,
    );

/// Live event details, guest import and RSVP over the Event planner API.
class EventSpace extends AsyncNotifier<EventSpaceState> {
  EventSpace(this.workspaceId);

  final String workspaceId;

  @override
  Future<EventSpaceState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(eventRepositoryProvider);
    final snapshot = await guardSession(ref, () => repo.load(workspaceId));
    return (snapshot: snapshot, saving: false);
  }

  /// Saves the event details form. Text fields are sent trimmed (an empty
  /// optional field clears it); [capacity] is whole guests and [budget] naira.
  /// [mealOptions] and [groups] are comma-separated; FAQs without a question
  /// are dropped. Fields left null are not sent.
  Future<void> updateDetails({
    required String name,
    required String hosts,
    required DateTime? date,
    required String startTime,
    required String venue,
    required String address,
    required String dressCode,
    required String capacity,
    required String budget,
    required DateTime? rsvpDeadline,
    required String description,
    String? tagline,
    String? mealOptions,
    String? groups,
    String? giftNote,
    List<(String, String)>? faqs,
    bool? rsvpOpen,
  }) async {
    final title = name.trim();
    if (title.isEmpty) throw EventInputError.name;
    final clock = startTime.trim();
    if (clock.isNotEmpty &&
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(clock)) {
      throw EventInputError.time;
    }
    final seats = capacity.trim().isEmpty ? 0 : int.tryParse(capacity.trim());
    if (seats == null || seats < 0 || seats > 100000) {
      throw EventInputError.capacity;
    }
    final plain = budget.replaceAll(RegExp(r'[,\s₦]'), '');
    final kobo = plain.isEmpty ? 0 : parseWorkspaceAmount(plain);
    if (kobo == null || kobo < 0) throw EventInputError.budget;
    String? day(DateTime? d) =>
        d == null ? null : DateFormat('yyyy-MM-dd').format(d);
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    List<String> list(String value) => [
      for (final part in value.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    await _write(
      (repo) => repo.updateEvent(workspaceId, {
        'name': title,
        'hosts': text(hosts),
        'date': day(date),
        'start_time': text(clock),
        'venue': text(venue),
        'address': text(address),
        'dress_code': text(dressCode),
        'capacity': seats == 0 ? null : seats,
        'budget': kobo == 0
            ? null
            : kobo % 100 == 0
            ? kobo ~/ 100
            : double.parse((kobo / 100).toStringAsFixed(2)),
        'rsvp_deadline': day(rsvpDeadline),
        'description': text(description),
        if (tagline != null) 'tagline': text(tagline),
        if (mealOptions != null) 'meal_options': list(mealOptions),
        if (groups != null) 'groups': list(groups),
        if (giftNote != null) 'gift_note': text(giftNote),
        if (faqs != null)
          'faqs': [
            for (final (q, a) in faqs)
              if (q.trim().isNotEmpty) {'q': q.trim(), 'a': a.trim()},
          ],
        'rsvp_open': ?rsvpOpen,
      }),
    );
  }

  /// Opens or closes RSVPs from the share link, as the web's switch does.
  Future<void> setRsvpOpen(bool open) {
    final name = dashboardText(state.value?.snapshot.event['name']);
    return _write(
      (repo) =>
          repo.updateEvent(workspaceId, {'name': name, 'rsvp_open': open}),
    );
  }

  /// Imports guests; [lines] are "name, phone-or-email, seats" (contact and
  /// seats optional, seats 1 to 100).
  Future<void> importGuests(String lines, {String? group}) async {
    final rows = [
      for (final line in lines.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (rows.isEmpty || rows.any((row) => !_validLine(row))) {
      throw EventInputError.guests;
    }
    await _write(
      (repo) => repo.importGuests(
        workspaceId,
        rows.join('\n'),
        group: group?.trim().isEmpty ?? true ? null : group!.trim(),
      ),
    );
  }

  static bool _validLine(String line) {
    final parts = line.split(',').map((s) => s.trim()).toList();
    if (parts.first.isEmpty || parts.length > 3) return false;
    if (parts.length == 3) {
      final seats = int.tryParse(parts[2]);
      return seats != null && seats >= 1 && seats <= 100;
    }
    return true;
  }

  /// Adds a guest, or saves changes to [existing] if it's unchanged on the
  /// server. Blank text fields and unpicked options are sent as `null`.
  Future<void> saveGuest(
    EventGuestDraft draft, {
    WorkspaceRecord? existing,
  }) async {
    final name = draft.name.trim();
    if (name.isEmpty) throw EventInputError.guestName;
    if (draft.seats < 1 || draft.seats > 100) throw EventInputError.guestSeats;
    final email = draft.email.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw EventInputError.guestEmail;
    }
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    String? pick(String? value) =>
        value == null || value.isEmpty ? null : value;
    final guest = <String, Object?>{
      'id': existing?.id,
      'name': name,
      'email': text(email),
      'phone': text(draft.phone),
      'group': pick(draft.group),
      'party_size': draft.seats,
      'meal': pick(draft.meal),
      'dietary': text(draft.dietary),
      'table_id': pick(draft.tableId),
      'note': text(draft.note),
      'vip': draft.vip,
    };
    if (existing == null) {
      await _write((repo) => repo.saveGuest(workspaceId, guest));
      return;
    }
    await _withLatest((repo, latest) {
      final current = latest.workspace
          .items(WorkspaceSection.guests)
          .where((g) => g.id == existing.id)
          .firstOrNull;
      if (current == null || current.title != existing.title) {
        throw EventInputError.changed;
      }
      return repo.saveGuest(workspaceId, guest);
    });
  }

  /// Sets a guest's reply; [rsvp] is one of [eventRsvpValues].
  Future<void> setRsvp(WorkspaceRecord guest, String rsvp) async {
    if (!eventRsvpValues.contains(rsvp)) throw EventInputError.rsvp;
    await _onGuest(guest, 'set_rsvp', {'rsvp': rsvp});
  }

  /// Runs one `guest-action` (`invite`, `set_rsvp`, `set_group`,
  /// `set_table` or `delete`) on several [guests]. Stops if any has gone or
  /// been renamed on the server.
  Future<void> bulk(
    List<WorkspaceRecord> guests,
    String action, [
    Map<String, Object?> extra = const {},
  ]) async {
    if (guests.isEmpty) return;
    if (action == 'set_rsvp' && !eventRsvpValues.contains(extra['rsvp'])) {
      throw EventInputError.rsvp;
    }
    await _withLatest((repo, latest) {
      final names = {
        for (final g in latest.workspace.items(WorkspaceSection.guests))
          g.id: g.title,
      };
      if (guests.any((g) => names[g.id] != g.title)) {
        throw EventInputError.changed;
      }
      return repo.guestAction(workspaceId, action, [
        for (final g in guests) g.id,
      ], extra);
    });
  }

  /// Marks the guest's invitation as sent.
  Future<void> invite(WorkspaceRecord guest) => _onGuest(guest, 'invite');

  Future<void> removeGuest(WorkspaceRecord guest) => _onGuest(guest, 'delete');

  Future<void> _onGuest(
    WorkspaceRecord quote,
    String action, [
    Map<String, Object?> extra = const {},
  ]) => _withLatest((repo, latest) {
    final current = latest.workspace
        .items(WorkspaceSection.guests)
        .where((g) => g.id == quote.id)
        .firstOrNull;
    if (current == null || current.title != quote.title) {
      throw EventInputError.changed;
    }
    return repo.guestAction(workspaceId, action, [quote.id], extra);
  });

  /// Reloads, then runs [action] against the latest snapshot; a failure
  /// refreshes the screen so the user sees what changed.
  Future<void> _withLatest(
    Future<EventSnapshot> Function(EventRepository, EventSnapshot) action,
  ) => _write((repo) async {
    final latest = await guardSession(ref, () => repo.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return action(repo, latest);
  }, reconcileOnFailure: true);

  Future<void> _write(
    Future<EventSnapshot> Function(EventRepository) action, {
    bool reconcileOnFailure = false,
  }) async {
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
            state.value?.snapshot.workspace,
            current.snapshot.workspace,
          )) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}
