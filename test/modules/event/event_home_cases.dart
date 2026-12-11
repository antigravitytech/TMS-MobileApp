part of 'live_event_test.dart';

void _testHome(
  (ProviderContainer, _EventTransport, EnglishCatalog) Function() fixture,
) {
  test('runs the checklist and notices on the Space API', () async {
    final (container, transport, _) = fixture();
    final provider = eventBoardProvider(_event.id);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final board = container.read(provider.notifier);
    List<WorkspaceRecord> items(WorkspaceSection section) =>
        container.read(provider).requireValue.space.items(section).toList();

    expect(items(WorkspaceSection.prep).single.title, 'Book the DJ');
    await expectLater(board.addTodo(' '), throwsA(EventBoardError.todo));
    await board.addTodo(
      ' Confirm the cake ',
      owner: 'u-ada',
      due: DateTime(2026, 12, 15),
      note: 'Three tiers',
    );
    expect(transport.spaceWrites.last, {
      'module': 'prep',
      'action': 'add',
      'fields': {
        'title': 'Confirm the cake',
        'owner': 'u-ada',
        'due': '2026-12-15',
        'note': 'Three tiers',
      },
    });
    final cake = items(
      WorkspaceSection.prep,
    ).singleWhere((todo) => todo.title == 'Confirm the cake');
    await board.setTodoStage(cake, 1);
    expect(transport.spaceWrites.last, {
      'module': 'prep',
      'action': 'status',
      'item': cake.id,
      'status': 'doing',
    });
    await board.removeTodo(cake);
    expect(transport.prep.map((row) => row['id']), ['todo-1']);

    await expectLater(board.postNotice(''), throwsA(EventBoardError.notice));
    await board.postNotice('Rehearsal moved to 5pm');
    final notice = items(WorkspaceSection.notices).single;
    expect(notice.title, 'Rehearsal moved to 5pm');
    await board.removeNotice(notice);
    expect(transport.spaceWrites.last, {
      'module': 'notices',
      'action': 'remove',
      'item': notice.id,
    });
  });

  test('saves the web planner details and opens or closes RSVPs', () async {
    final (container, transport, _) = fixture();
    final provider = eventSpaceProvider(_event.id);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    final space = container.read(provider.notifier);
    await space.updateDetails(
      name: 'Chinwe & Dayo',
      hosts: '',
      date: null,
      startTime: '',
      venue: '',
      address: '',
      dressCode: '',
      capacity: '',
      budget: '',
      rsvpDeadline: null,
      description: '',
      tagline: ' Come celebrate ',
      mealOptions: 'Jollof, , Fried rice ',
      groups: 'Family,Friends',
      giftNote: '',
      faqs: [('Is there parking?', ' Yes '), (' ', 'Dropped')],
      rsvpOpen: false,
    );
    expect(transport.lastPut, containsPair('tagline', 'Come celebrate'));
    expect(transport.lastPut?['meal_options'], ['Jollof', 'Fried rice']);
    expect(transport.lastPut?['groups'], ['Family', 'Friends']);
    expect(transport.lastPut?['gift_note'], isNull);
    expect(transport.lastPut?['faqs'], [
      {'q': 'Is there parking?', 'a': 'Yes'},
    ]);
    expect(transport.lastPut?['rsvp_open'], isFalse);
    await space.setRsvpOpen(true);
    expect(transport.lastPut, {'name': 'Chinwe & Dayo', 'rsvp_open': true});
  });

  testWidgets('shows the event Home, quick add, door, checklist and share', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
    }
    transport.programme.add({
      'id': 'p-1',
      'title': 'Guests arrive',
      'start': '14:00',
      'duration_min': 30,
      'status': 'pending',
    });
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
    // The hero, the four tiles and the bottom bar.
    expect(find.text('Share invite'), findsOneWidget);
    expect(find.text('Guest page'), findsOneWidget);
    expect(find.text('Seats confirmed'), findsOneWidget);
    expect(find.text('Awaiting reply'), findsOneWidget);
    expect(find.text('Budget used'), findsOneWidget);
    expect(find.text('Next up'), findsOneWidget);
    expect(find.text('Guests arrive'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tap(find.text('Share invite'));
    expect(find.text('https://web.example.test/e/secret'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    await tap(find.text('Guests can RSVP'));
    expect(transport.lastPut, {
      'name': 'Chinwe & Dayo\'s Wedding',
      'rsvp_open': false,
    });
    expect(find.text('RSVPs are closed'), findsOneWidget);
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();

    await tap(find.byTooltip('Quick add'));
    for (final label in [
      'Check in guests',
      'Seat guests',
      'Pay a vendor',
      'Run the day',
      'New task',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Guest list'), findsWidgets);
    await tap(find.text('Check in guests'));
    expect(find.textContaining('checked in of'), findsOneWidget);

    await tap(find.text('Checklist').first);
    expect(find.text('Book the DJ'), findsOneWidget);
    expect(find.textContaining('Who: Ada Obi'), findsOneWidget);
    await tap(find.text('To do').last);
    expect(transport.spaceWrites.last, {
      'module': 'prep',
      'action': 'status',
      'item': 'todo-1',
      'status': 'doing',
    });
    await tap(find.text('Add to-do').first);
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Confirm the cake tasting'),
      'Order the cake',
    );
    await tap(find.text('Add to-do').last);
    expect(transport.spaceWrites.last['fields'], {'title': 'Order the cake'});
    expect(find.text('Order the cake'), findsOneWidget);

    await tap(find.text('Notices').first);
    await tester.enterText(find.byType(TextField).first, 'Rehearsal at 5');
    await tap(find.text('Post'));
    expect(transport.notices.single['text'], 'Rehearsal at 5');

    // More lists the event planner's pages first, as the web sidebar does.
    await tap(find.text('More'));
    expect(find.text('EVENT'), findsOneWidget);
    expect(find.text('Checklist'), findsOneWidget);
    expect(find.text('Programme'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
