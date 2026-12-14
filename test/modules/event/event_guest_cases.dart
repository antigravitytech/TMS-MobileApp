part of 'live_event_test.dart';

void _testGuests(
  (ProviderContainer, _EventTransport, EnglishCatalog) Function() fixture,
) {
  EventGuestDraft draft({
    String name = 'Ada Bello',
    String email = '',
    int seats = 2,
  }) => (
    name: name,
    phone: ' +234 803 111 2233 ',
    email: email,
    group: 'Friends',
    seats: seats,
    meal: 'Jollof',
    tableId: '',
    dietary: 'No pepper',
    note: '',
    vip: true,
  );

  test('adds and edits one guest through save-guest', () async {
    final (container, transport, _) = fixture();
    final provider = eventSpaceProvider(_event.id);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final space = container.read(provider.notifier);

    await expectLater(
      space.saveGuest(draft(name: ' ')),
      throwsA(EventInputError.guestName),
    );
    await expectLater(
      space.saveGuest(draft(seats: 0)),
      throwsA(EventInputError.guestSeats),
    );
    await expectLater(
      space.saveGuest(draft(email: 'ada@')),
      throwsA(EventInputError.guestEmail),
    );
    await space.saveGuest(draft());
    expect(transport.lastPost, {
      'id': null,
      'name': 'Ada Bello',
      'email': null,
      'phone': '+234 803 111 2233',
      'group': 'Friends',
      'party_size': 2,
      'meal': 'Jollof',
      'dietary': 'No pepper',
      'table_id': null,
      'note': null,
      'vip': true,
    });
    final ada = container
        .read(provider)
        .requireValue
        .snapshot
        .workspace
        .items(WorkspaceSection.guests)
        .singleWhere((g) => g.title == 'Ada Bello');
    expect(ada.fields['phone'], '+234 803 111 2233');
    expect(ada.fields['vip'], 'true');

    await space.saveGuest(draft(name: 'Ada Bello-Obi'), existing: ada);
    expect(transport.lastPost?['id'], ada.id);
    expect(transport.lastPost?['name'], 'Ada Bello-Obi');

    // A guest renamed on the server is refused.
    transport.guests.singleWhere((g) => g['id'] == ada.id)['name'] = 'Ada B';
    await expectLater(
      space.saveGuest(draft(), existing: ada),
      throwsA(EventInputError.changed),
    );
  });

  testWidgets('adds a guest from the form and imports a list into a group', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final splash = find.byType(SplashScreen);
    for (var i = 0; i < 20 && splash.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(splash);
    await tap(find.text('Guest list').first);
    expect(find.text('Import list'), findsOneWidget);

    // Add one guest, then another, from the same sheet.
    await tap(find.text('Add guest'));
    expect(find.text('Seats on this invitation'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Mr & Mrs Okafor'),
      'Bola Ade',
    );
    await tap(find.byTooltip('One seat more'));
    await tap(find.text('Save and add another'));
    expect(transport.lastPost?['name'], 'Bola Ade');
    expect(transport.lastPost?['party_size'], 2);
    expect(find.text('Save guest'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Mr & Mrs Okafor'),
      'Kemi Ogun',
    );
    await tap(find.text('Save guest'));
    expect(transport.lastPost?['name'], 'Kemi Ogun');
    expect(transport.lastPost?['party_size'], 1);
    expect(find.text('Save guest'), findsNothing);

    // Import a list and put everyone in Friends, once the toast is gone.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Import list'));
    expect(find.text('Import a guest list'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Uncle Ben, 4\nTayo, tayo@mail.com',
    );
    await tester.pump();
    expect(find.text('2 guests ready to import'), findsOneWidget);
    await tap(find.text('No group'));
    await tap(find.text('Friends').last);
    await tap(find.widgetWithText(TmsButton, 'Import list'));
    expect(transport.lastPost, {
      'text': 'Uncle Ben, 4\nTayo, tayo@mail.com',
      'group': 'Friends',
    });

    // Edit from the guest's sheet, after the toast has gone.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    // Tunde's short status keeps the row compact in the test font.
    await tap(find.textContaining('Tunde ×', findRichText: true));
    await tap(find.text('Edit guest'));
    await tap(find.byTooltip('One seat more'));
    await tap(find.text('Save guest'));
    expect(transport.lastPost?['id'], 'g-3');
    expect(transport.lastPost?['party_size'], 2);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  test('runs bulk guest actions and refuses a stale selection', () async {
    final (container, transport, _) = fixture();
    final provider = eventSpaceProvider(_event.id);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final space = container.read(provider.notifier);
    List<WorkspaceRecord> guests() => container
        .read(provider)
        .requireValue
        .snapshot
        .workspace
        .items(WorkspaceSection.guests)
        .toList();

    final picked = guests().where((g) => g.id != 'g-1').toList();
    await space.bulk(picked, 'set_group', {'group': 'Friends'});
    expect(transport.lastPost, {
      'action': 'set_group',
      'guest_ids': ['g-2', 'g-3'],
      'group': 'Friends',
    });
    await expectLater(
      space.bulk(picked, 'set_rsvp', {'rsvp': 'yes'}),
      throwsA(EventInputError.rsvp),
    );
    transport.guests.singleWhere((g) => g['id'] == 'g-3')['name'] = 'T';
    await expectLater(
      space.bulk(picked, 'invite'),
      throwsA(EventInputError.changed),
    );
  });

  testWidgets('searches, filters by group and acts on picked guests', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
    }
    transport.guests.first['group'] = 'Family';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final splash = find.byType(SplashScreen);
    for (var i = 0; i < 20 && splash.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder row(String name) =>
        find.textContaining('$name ×', findRichText: true);

    await tap(splash);
    await tap(find.text('Guest list').first);
    expect(find.widgetWithText(TmsChip, 'Not invited yet'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'tun');
    await tester.pumpAndSettle();
    expect(row('Tunde'), findsOneWidget);
    expect(row('Chinwe Eke'), findsNothing);
    await tap(find.byTooltip('Clear search'));
    expect(row('Chinwe Eke'), findsOneWidget);

    await tap(find.text('Group: All'));
    await tap(find.text('Family').last);
    expect(row('Mr & Mrs Okafor'), findsOneWidget);
    expect(row('Tunde'), findsNothing);
    await tap(find.text('Group: Family'));
    await tap(find.text('All').last);
    expect(row('Tunde'), findsOneWidget);

    // Long-press starts picking; taps then add to it.
    await tester.longPress(row('Chinwe Eke'));
    await tester.pumpAndSettle();
    // The selection bar pushes the list down; scroll Tunde into view.
    await tester.drag(row('Chinwe Eke'), const Offset(0, -250));
    await tester.pumpAndSettle();
    await tap(row('Tunde'));
    expect(find.text('2 selected'), findsOneWidget);
    await tap(find.text('Send invites'));
    expect(transport.lastPost, {
      'action': 'invite',
      'guest_ids': ['g-2', 'g-3'],
    });
    expect(find.text('2 selected'), findsNothing);

    await tester.longPress(row('Chinwe Eke'));
    await tester.pumpAndSettle();
    await tap(find.text('Mark as'));
    await tap(find.text('Can’t come').last);
    expect(transport.lastPost, {
      'action': 'set_rsvp',
      'guest_ids': ['g-2'],
      'rsvp': 'declined',
    });

    // The door has search but no reply or group chips.
    await tap(find.text('Check-in at the door'));
    expect(find.widgetWithText(TmsChip, 'All'), findsNothing);
    expect(find.text('Group: All'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
