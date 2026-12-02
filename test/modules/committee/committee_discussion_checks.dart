part of 'committee_live_test.dart';

void _registerDiscussionChecks(
  ProviderContainer Function() getContainer,
  _CommitteeTransport Function() getTransport,
  EnglishCatalog Function() getCatalog,
) {
  test(
    'posts minutes and uses authoritative decision totals and vote indices',
    () async {
      final container = getContainer();
      final transport = getTransport();
      final boardProvider = committeeBoardProvider(_workspace.id);
      final homeProvider = liveHomeProvider(_workspace);
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(boardProvider, (_, _) {});
      container.listen(homeProvider, (_, _) {});
      await container.read(boardProvider.future);
      await container.read(homeProvider.future);
      final board = container.read(boardProvider.notifier);

      await expectLater(
        board.postMinutes('   '),
        throwsA(CommitteeInputError.minutes),
      );
      await board.postMinutes('  Budget approved.\nSend the receipts. ');
      expect(transport.writes.last, {
        'module': 'minutes',
        'action': 'add',
        'fields': {'title': 'Budget approved.\nSend the receipts.'},
      });
      final minute = container
          .read(boardProvider)
          .requireValue
          .workspace
          .items(WorkspaceSection.minutes)
          .single;
      expect(minute.title, 'Budget approved.\nSend the receipts.');
      expect(minute.fields, containsPair('read', '1'));
      expect(minute.fields, containsPair('of', '4'));
      expect(minute.date, DateTime.utc(2026, 12, 9, 17, 30));

      await expectLater(
        board.createDecision('Pick a venue', 'Hall\nhall'),
        throwsA(CommitteeInputError.options),
      );
      await board.createDecision('Pick a venue', '  Hall\n\nCourtyard ');
      expect(transport.writes.last, {
        'module': 'decisions',
        'action': 'add',
        'fields': {'title': 'Pick a venue', 'options': 'Hall, Courtyard'},
      });
      transport.otherVotes = 2;
      final poll = container
          .read(boardProvider)
          .requireValue
          .workspace
          .items(WorkspaceSection.decisions)
          .single;
      await board.vote(poll, 0);
      expect(transport.writes.last, {
        'module': 'decisions',
        'action': 'vote',
        'option': 0,
      });
      var home = await container.read(homeProvider.future);
      var decision = home.space!.items(WorkspaceSection.decisions).single;
      expect(decision.vote, 0);
      expect(decision.votes, [3, 0]);

      await board.vote(decision, 1);
      home = await container.read(homeProvider.future);
      decision = home.space!.items(WorkspaceSection.decisions).single;
      expect(decision.vote, 1);
      expect(decision.votes, [2, 1]);
      await expectLater(
        board.createDecision('Replace poll', 'Yes\nNo'),
        throwsA(CommitteeInputError.existingDecision),
      );
      expect(transport.writes, hasLength(4));
    },
  );

  testWidgets(
    'Quick add posts minutes and a decision, then Home opens the live vote',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final container = getContainer();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TmsApp(assetLoader: getCatalog()),
        ),
      );
      await tester.pump();
      final router = container.read(routerConfigProvider);
      await router.replaceAll([NamedRoute(TmsRoute.home.name)]);
      await tester.pumpAndSettle();

      Future<void> choose(String name) async {
        await tester.tap(find.byTooltip('Quick add'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }

      await choose('Take minutes');
      await tester.enterText(
        find.byType(TextField).first,
        'Finalise the mailing list.',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Post minutes'));
      await tester.pumpAndSettle();
      expect(find.text('Posted minutes'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await choose('Put to a vote');
      await tester.enterText(
        find.byType(TextField).at(0),
        'Where should we meet?',
      );
      await tester.enterText(find.byType(TextField).at(1), 'Annex\nHall');
      final save = find.widgetWithText(FilledButton, 'Start poll');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Decisions').last);
      await tester.pumpAndSettle();
      expect(router.current.path, TmsRoute.workspacePlan.path);
      expect(find.text('Where should we meet?'), findsOneWidget);
      await tester.tap(find.text('Hall'));
      await tester.pumpAndSettle();
      expect(find.text('1 vote cast'), findsOneWidget);
      expect(find.textContaining('Hall  ✓'), findsOneWidget);
    },
  );
}
