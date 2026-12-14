part of 'live_club_sessions_test.dart';

void _testNotices(
  (ProviderContainer, _SpaceTransport, EnglishCatalog) Function() fixture,
) {
  testWidgets('posts Club notices and refreshes the Home count', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    final tap = await _startHome(tester, container, catalog);

    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Post notice'));
    const message = 'Clubhouse opens at nine.';
    await tester.enterText(find.byType(TextField), '  $message  ');
    transport.failNext = true;
    await tap(find.text('Post'));
    expect(find.text('Please check your input and try again.'), findsOneWidget);
    expect(find.text('  $message  '), findsOneWidget);
    expect(transport.notices, isEmpty);

    await tap(find.text('Post'));
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'add',
      'fields': {'title': message},
    });
    // Home's notice figure shows the newest notice.
    final noticesCard = find.widgetWithText(IndividualKpi, message);
    expect(noticesCard, findsOneWidget);
    expect(
      find.descendant(of: noticesCard, matching: find.text('1')),
      findsOneWidget,
    );

    await tap(noticesCard);
    expect(find.text(message), findsOneWidget);
    expect(find.text('Read by 0 of 4'), findsOneWidget);
    final record = container
        .read(clubSpaceProvider(_club.id))
        .requireValue
        .workspace
        .items(WorkspaceSection.notices)
        .single;
    expect(record.date, DateTime.utc(2026, 11, 27, 10, 2).toLocal());

    const second = 'Bring both kits.';
    await tester.enterText(find.byType(TextField), second);
    await tap(find.text('Post'));
    expect(find.text(second), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(second)).dy,
      lessThan(tester.getTopLeft(find.text(message)).dy),
    );
    expect(find.textContaining('Read by'), findsOneWidget);

    await tap(find.byTooltip('Remove').first);
    await tap(find.text('Remove').last);
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'remove',
      'item': 'item-3',
    });
    expect(find.text(second), findsNothing);
  });
}
