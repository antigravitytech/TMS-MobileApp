part of 'live_event_test.dart';

void _testSeating(
  Future<EventSpace> Function() ready,
  List<WorkspaceRecord> Function() guests,
  _EventTransport Function() fixture,
  ProviderContainer Function() container,
) {
  test(
    'assigns by table ID, keeps guest groups, and enforces capacity',
    () async {
      final transport = fixture();
      transport.event['tables'] = [
        {
          'id': 't1',
          'name': 'Family',
          'seats': 1,
          'shape': 'round',
          'x': 12,
          'y': 20,
        },
        {
          'id': 't2',
          'name': 'Family',
          'seats': 4,
          'shape': 'long',
          'x': 60,
          'y': 40,
        },
      ];
      transport.guests.first['group'] = 'Family';
      final space = await ready();
      final guest = guests().first;
      await expectLater(
        space.setTable(guest, 't1'),
        throwsA(EventInputError.tableFull),
      );
      expect(transport.lastPost, isNull);
      await space.setTable(guest, 't2');
      expect(transport.lastPost, {
        'action': 'set_table',
        'guest_ids': ['g-1'],
        'table_id': 't2',
      });
      expect(guests().first.fields['tableId'], 't2');
      expect(guests().first.group, 'Family');

      final view = container()
          .read(eventSpaceProvider(_event.id))
          .requireValue
          .snapshot
          .workspace;
      final table = view.items(WorkspaceSection.seating).last;
      expect(
        (table.id, table.duration, table.fields['shape'], table.fields['px']),
        ('t2', 4, 'long', '60'),
      );
      await expectLater(
        space.removeTable(table),
        throwsA(EventInputError.tableOccupied),
      );
      await space.setTable(guests().first, null);
      expect(transport.lastPost?['table_id'], isNull);
      expect(guests().first.fields['tableId'], isNull);
      await space.removeTable(table);
      expect((transport.lastPut!['tables'] as List).map((t) => t['id']), [
        't1',
      ]);
    },
  );

  test('upserts one table and preserves its neighbors', () async {
    final transport = fixture();
    final neighbor = {
      'id': 't-existing',
      'name': 'Friends',
      'seats': 5,
      'shape': 'round',
      'x': 12,
      'y': 20,
    };
    transport.event['tables'] = [neighbor];
    final space = await ready();
    final draftId = EventSeatingActions.newTableId();
    Future<void> create() => space.saveTable(
      draftId: draftId,
      name: ' Wedding party ',
      seats: '8',
      shape: EventTableShape.long,
      x: '62',
      y: '35',
    );
    transport.loseTableResponse = true;
    await expectLater(create(), throwsA(isA<AccountFailure>()));
    await create();
    final rows = (transport.lastPut!['tables'] as List)
        .cast<Map<String, dynamic>>();
    expect(rows.first, neighbor);
    expect(rows.last, containsPair('name', 'Wedding party'));
    expect(rows.last, containsPair('shape', 'long'));
    expect(rows.last['id'], matches(RegExp(r'^[a-f0-9-]{36}$')));
    expect(rows, hasLength(2));

    final table = container()
        .read(eventSpaceProvider(_event.id))
        .requireValue
        .snapshot
        .workspace
        .items(WorkspaceSection.seating)
        .last;
    await space.saveTable(
      original: table,
      name: 'Wedding party',
      seats: '10',
      shape: EventTableShape.long,
      x: '62',
      y: '35',
    );
    final updated = (transport.lastPut!['tables'] as List).last as Map;
    expect(updated['id'], table.id);
    expect(updated['seats'], 10);
  });

  test('rejects stale door toggles and can undo a check-in', () async {
    final transport = fixture();
    final space = await ready();
    final quote = guests().first;
    await space.toggleCheckIn(quote);
    expect(transport.lastPost, {
      'action': 'check_in',
      'guest_ids': ['g-1'],
    });
    await expectLater(
      space.toggleCheckIn(quote),
      throwsA(EventInputError.changed),
    );
    await space.toggleCheckIn(guests().first);
    expect(transport.lastPost, {
      'action': 'check_in',
      'guest_ids': ['g-1'],
      'undo': true,
    });
  });
}
