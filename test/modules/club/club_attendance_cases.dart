part of 'live_club_sessions_test.dart';

void _testAttendance(
  (ProviderContainer, _SpaceTransport, EnglishCatalog) Function() fixture,
) {
  testWidgets('opens and updates Club attendance from Quick add', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    await _startHome(tester, container, catalog);

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Take attendance'));
    expect(
      find.text('Add a member to start tracking attendance.'),
      findsOneWidget,
    );
    await tap(find.text('+ Add member'));
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Enter the member’s name.'), findsOneWidget);
    expect(transport.writes, isEmpty);

    await tester.enterText(find.byType(TextField), '  Ada  ');
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(transport.writes.single, {
      'module': 'attendance',
      'action': 'add',
      'fields': {'title': 'Ada'},
    });
    expect(find.text('Ada'), findsOneWidget);

    final segments = find.byType(KitSegment<ClubAttendanceMark>);
    ClubAttendanceMark? selected() =>
        tester.widget<KitSegment<ClubAttendanceMark>>(segments).selected;
    Finder choice(String label) =>
        find.descendant(of: segments, matching: find.text(label));
    expect(selected(), isNull);

    transport.failNext = true;
    await tap(choice('Present'));
    expect(selected(), isNull);
    expect(find.text('Please check your input and try again.'), findsOneWidget);

    for (final (label, mark, status) in const [
      ('Maybe', ClubAttendanceMark.maybe, 'maybe'),
      ('Absent', ClubAttendanceMark.absent, 'no'),
      ('Present', ClubAttendanceMark.present, 'yes'),
    ]) {
      await tap(choice(label));
      expect(transport.writes.last, {
        'module': 'attendance',
        'action': 'status',
        'item': transport.attendance.single['id'],
        'status': status,
      });
      expect(selected(), mark);
    }

    await tap(find.byTooltip('Back'));
    final attendanceCard = find.widgetWithText(IndividualKpi, 'Marked present');
    expect(
      find.descendant(of: attendanceCard, matching: find.text('1/1')),
      findsOneWidget,
    );
    await tap(attendanceCard);
    expect(selected(), ClubAttendanceMark.present);
  });
}
