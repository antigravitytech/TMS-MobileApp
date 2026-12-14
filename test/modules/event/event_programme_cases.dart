part of 'live_event_test.dart';

void _testProgramme(
  (ProviderContainer, _EventTransport, EnglishCatalog) Function() fixture,
) {
  test(
    'saves and edits items, respects server order, and rejects stale run actions',
    () async {
      final (container, transport, _) = fixture();
      final provider = liveEventProgrammeProvider(_event.id);
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final programme = container.read(provider.notifier);
      List<EventProgrammeItem> items() =>
          container.read(provider).requireValue.items;
      EventProgrammeDraft draft(String title) => (
        title: title,
        segment: EventProgrammeSegment.ceremony,
        start: '14:05',
        duration: '20',
        location: 'Hall',
        owner: 'Ada',
        notes: '',
        vendorId: 'v-1',
        public: true,
      );

      await expectLater(
        programme.save(draft(' ')),
        throwsA(EventProgrammeError.title),
      );
      await programme.save(draft('Procession'));
      expect(transport.programmeWrites.single, {
        'title': 'Procession',
        'segment': 'ceremony',
        'start': '14:05',
        'duration_min': 20,
        'location': 'Hall',
        'owner': 'Ada',
        'notes': null,
        'vendor_id': 'v-1',
        'status': 'pending',
        'public': true,
      });
      final original = items().single;
      await programme.save(draft('Entrance'), original: original);
      expect(transport.programmeWrites.last['id'], original.id);
      expect(items().single.title, 'Entrance');
      await programme.save(draft('Vows'));
      await programme.move(items().last, up: true);
      expect(items().map((row) => row.title), ['Vows', 'Entrance']);
      await programme.retime('15:00');
      expect(transport.programmeWrites.last, {
        'action': 'retime',
        'start': '15:00',
      });
      expect(items().map((row) => row.start), ['15:00', '15:20']);

      await programme.startRun();
      final live = items().first;
      expect(live.status, EventProgrammeStatus.live);
      await programme.advanceRun(live);
      expect(items().map((row) => row.status), [
        EventProgrammeStatus.done,
        EventProgrammeStatus.live,
      ]);
      final writes = transport.programmeWrites.length;
      await expectLater(
        programme.setStatus(items().first, EventProgrammeStatus.live),
        throwsA(EventProgrammeError.changed),
      );
      await expectLater(
        programme.advanceRun(live),
        throwsA(EventProgrammeError.changed),
      );
      expect(transport.programmeWrites, hasLength(writes));
      await programme.advanceRun(items().last);
      expect(
        items().every((row) => row.status == EventProgrammeStatus.done),
        isTrue,
      );
      await programme.remove(items().last);
      expect(items().single.title, 'Vows');
    },
  );

  testWidgets(
    'opens Programme from Quick add and starts, advances, and finishes the run',
    (tester) async {
      final (container, transport, catalog) = fixture();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      transport.programme.addAll([
        for (final (id, title, start) in [
          ('p1', 'Procession', '15:00'),
          ('p2', 'Vows', '14:00'),
        ])
          {
            'id': id,
            'title': title,
            'start': start,
            'duration_min': 20,
            'segment': 'ceremony',
            'status': 'pending',
            'public': true,
          },
      ]);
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
      await tap(find.byTooltip('Quick add'));
      await tap(find.text('Run the day'));
      expect(transport.programmeWrites, isEmpty);
      expect(
        tester.getTopLeft(find.text('Procession')).dy,
        lessThan(tester.getTopLeft(find.text('Vows')).dy),
      );
      await tap(find.text('Run the day'));
      expect(find.text('Now: Procession'), findsOneWidget);
      await tap(find.text('Next'));
      expect(find.text('Now: Vows'), findsOneWidget);
      expect(transport.programme.first['status'], 'done');
      await tap(find.text('Finish programme'));
      expect(find.text('Now: Vows'), findsNothing);
      expect(
        transport.programme.every((row) => row['status'] == 'done'),
        isTrue,
      );

      // A new item follows the last one: its part of the day, starting
      // when it ends, with the web's 15-minute default.
      await tap(find.text('Add programme item'));
      expect(find.text('Add to the programme'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TmsTextField, 'What happens'),
        'First dance',
      );
      await tap(find.text('Reception'));
      await tap(find.text('30'));
      await tester.enterText(
        find.widgetWithText(TmsTextField, 'Who leads it'),
        'MC Kunle',
      );
      await tap(find.widgetWithText(TmsButton, 'Save'));
      expect(transport.programmeWrites.last, {
        'title': 'First dance',
        'segment': 'reception',
        'start': '14:20',
        'duration_min': 30,
        'location': null,
        'owner': 'MC Kunle',
        'vendor_id': null,
        'notes': null,
        'public': true,
        'status': 'pending',
      });
      expect(find.text('Programme updated'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    },
  );
}
