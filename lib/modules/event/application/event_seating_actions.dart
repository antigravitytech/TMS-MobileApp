part of 'event_space.dart';

enum EventTableShape { round, long }

extension EventSeatingActions on EventSpace {
  Future<void> setTable(WorkspaceRecord quote, String? tableId) => _withLatest((
    repo,
    latest,
  ) {
    final view = EventView(latest.workspace, DateTime.now(), live: true);
    final guest = view.guests.where((row) => row.id == quote.id).firstOrNull;
    if (guest == null ||
        guest.title != quote.title ||
        guest.status != quote.status ||
        guest.fields['tableId'] != quote.fields['tableId'] ||
        EventView.guestsInParty(guest) != EventView.guestsInParty(quote)) {
      throw EventInputError.changed;
    }
    if (tableId != null) {
      if (guest.status != WorkspaceStatus.confirmed &&
          guest.status != WorkspaceStatus.maybe) {
        throw EventInputError.changed;
      }
      final table = view.tables.where((row) => row.id == tableId).firstOrNull;
      if (table == null) throw EventInputError.changed;
      final taken = view.seatedAt(tableId, except: guest.id);
      if (taken + EventView.guestsInParty(guest) > table.duration) {
        throw EventInputError.tableFull;
      }
    }
    return repo.guestAction(
      workspaceId,
      'set_table',
      [guest.id],
      {'table_id': tableId},
    );
  });

  Future<void> toggleCheckIn(WorkspaceRecord quote) =>
      _withLatest((repo, latest) {
        final guest = latest.workspace
            .items(WorkspaceSection.guests)
            .where((row) => row.id == quote.id)
            .firstOrNull;
        if (guest == null ||
            guest.title != quote.title ||
            guest.status != WorkspaceStatus.confirmed ||
            guest.checkedIn != quote.checkedIn) {
          throw EventInputError.changed;
        }
        return repo.guestAction(
          workspaceId,
          'check_in',
          [guest.id],
          {if (guest.checkedIn) 'undo': true},
        );
      });

  Future<void> saveTable({
    WorkspaceRecord? original,
    String? draftId,
    required String name,
    required String seats,
    required EventTableShape shape,
    required String x,
    required String y,
  }) async {
    final title = name.trim();
    if (title.isEmpty) throw EventInputError.tableName;
    final capacity = int.tryParse(seats.trim());
    if (capacity == null || capacity <= 0) throw EventInputError.tableSeats;
    final left = double.tryParse(x.trim().replaceAll(',', '.'));
    final top = double.tryParse(y.trim().replaceAll(',', '.'));
    if (left == null ||
        !left.isFinite ||
        left < 0 ||
        left > 100 ||
        top == null ||
        !top.isFinite ||
        top < 0 ||
        top > 100) {
      throw EventInputError.tablePosition;
    }
    final id = original?.id ?? draftId ?? newTableId();
    await _withLatest((repo, latest) {
      final view = EventView(latest.workspace, DateTime.now(), live: true);
      final tables = _eventTables(latest);
      if (original != null) {
        _requireSameTable(view, original);
        if (view.seatedAt(id) > capacity) throw EventInputError.tableFull;
      }
      final table = {
        'id': id,
        'name': title,
        'seats': capacity,
        'shape': shape.name,
        'x': left,
        'y': top,
      };
      final existing = original == null
          ? tables.where((row) => row['id'] == id).firstOrNull
          : null;
      if (existing != null) {
        if (table.entries.any((field) => existing[field.key] != field.value)) {
          throw EventInputError.changed;
        }
        return Future.value(latest);
      }
      return repo.updateEvent(workspaceId, {
        'tables': [
          for (final existing in tables)
            existing['id'] == id ? table : existing,
          if (original == null) table,
        ],
      });
    });
  }

  Future<void> removeTable(WorkspaceRecord original) => _withLatest((
    repo,
    latest,
  ) {
    final view = EventView(latest.workspace, DateTime.now(), live: true);
    _requireSameTable(view, original);
    if (view.guests.any((guest) => view.guestTableKey(guest) == original.id)) {
      throw EventInputError.tableOccupied;
    }
    return repo.updateEvent(workspaceId, {
      'tables': [
        for (final table in _eventTables(latest))
          if (table['id'] != original.id) table,
      ],
    });
  });

  static List<DashboardJson> _eventTables(EventSnapshot snapshot) {
    final tables = snapshot.event['tables'];
    if (tables is! List ||
        tables.any(
          (row) => row is! DashboardJson || dashboardText(row['id']).isEmpty,
        )) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return dashboardRows(tables);
  }

  static void _requireSameTable(EventView view, WorkspaceRecord original) {
    final current = view.tables
        .where((table) => table.id == original.id)
        .firstOrNull;
    if (current == null ||
        current.title != original.title ||
        current.duration != original.duration ||
        current.px != original.px ||
        current.py != original.py ||
        current.fields['shape'] != original.fields['shape']) {
      throw EventInputError.changed;
    }
  }

  static String newTableId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
