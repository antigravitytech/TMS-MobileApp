part of 'live_club_sessions_test.dart';

void _testAttendance(
  (ProviderContainer, _SpaceTransport, EnglishCatalog) Function() fixture,
) {
  testWidgets('Take attendance opens the list, where members are added, '
      'marked and removed', (tester) async {
    final (container, transport, catalog) = fixture();
    final tap = await _startHome(tester, container, catalog);

    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Take attendance'));
    expect(
      find.text('Add a member to start tracking attendance.'),
      findsOneWidget,
    );
    await tap(find.text('+ Add member'));
    final save = find.widgetWithText(TmsButton, 'Add member');
    await tap(save);
    expect(find.text('Enter the member’s name.'), findsOneWidget);
    expect(transport.writes, isEmpty);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '  Ada  ');
    await tester.enterText(fields.at(1), 'Striker');
    await tester.enterText(fields.at(2), 'Saturday training');
    await tap(save);
    expect(transport.writes.single, {
      'module': 'attendance',
      'action': 'add',
      'fields': {
        'title': 'Ada',
        'role': 'Striker',
        'group': 'Saturday training',
      },
    });
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Striker · Saturday training'), findsOneWidget);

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

    await tap(find.text('Overview'));
    final attendanceCard = find.widgetWithText(
      IndividualKpi,
      'Coming next session',
    );
    expect(
      find.descendant(of: attendanceCard, matching: find.text('1/1')),
      findsOneWidget,
    );
    await tap(attendanceCard);
    expect(selected(), ClubAttendanceMark.present);
    await tap(find.byTooltip('Remove'));
    await tap(find.text('Remove').last);
    expect(transport.attendance, isEmpty);
  });
}
