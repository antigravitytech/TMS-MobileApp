part of 'committee_live_test.dart';

void _registerDiscussionChecks(
  ProviderContainer Function() getContainer,
  _CommitteeTransport Function() getTransport,
  EnglishCatalog Function() getCatalog,
) {
  test('finds jobs in minutes', () {
    expect(
      committeeJobs(
        'We agreed to meet.\n  Chinwe to get quotes.\nJo to call\nto do',
      ),
      [
        (title: 'Chinwe to get quotes', owner: 'Chinwe'),
        (title: 'Jo to call', owner: 'Jo'),
      ],
    );
  });

  test(
    'posts minutes and turns their jobs into owned action items once',
    () async {
      final container = getContainer();
      final transport = getTransport();
      final boardProvider = committeeBoardProvider(_workspace.id);
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(boardProvider, (_, _) {});
      await container.read(boardProvider.future);
      final board = container.read(boardProvider.notifier);

      await expectLater(
        board.postMinutes('   '),
        throwsA(CommitteeInputError.minutes),
      );
      final added = await board.postMinutes(
        '  Budget approved.\nChinwe to get three quotes.\nAda to book the hall. ',
        createActions: true,
      );
      expect(added, 2);
      expect(transport.writes, [
        {
          'module': 'minutes',
          'action': 'add',
          'fields': {
            'title':
                'Budget approved.\nChinwe to get three quotes.\n'
                'Ada to book the hall.',
          },
        },
        {
          'module': 'actions',
          'action': 'add',
          // Chinwe is a member, so the item is theirs.
          'fields': {
            'title': 'Chinwe to get three quotes',
            'owner': 'u-chinwe',
          },
        },
        {
          'module': 'actions',
          'action': 'add',
          // Ada isn't, so the name stays as written.
          'fields': {'title': 'Ada to book the hall', 'owner': 'Ada'},
        },
      ]);
      final minute = container
          .read(boardProvider)
          .requireValue
          .workspace
          .items(WorkspaceSection.minutes)
          .single;
      expect(minute.fields, containsPair('read', '1'));
      expect(minute.fields, containsPair('of', '6'));
      expect(minute.date, DateTime.utc(2026, 12, 9, 17, 30));

      expect(await board.actionsFromMinutes(minute), 0);
      expect(transport.writes, hasLength(3));
    },
  );

  testWidgets(
    'Minutes turn their jobs into action items; a vote is a poll on Decisions',
    (tester) async {
      final container = getContainer();
      final transport = getTransport();
      final tap = await _start(tester, container, getCatalog());
      final router = container.read(routerConfigProvider);
      Future<void> choose(String name) async {
        await tap(find.byTooltip('Quick add'));
        await tap(find.text(name));
      }

      await choose('Take minutes');
      await tester.enterText(
        find.byType(TextField).first,
        'Budget approved.\nChinwe to get quotes.',
      );
      await tap(find.widgetWithText(TmsButton, 'Save minutes'));
      expect(find.text('Minutes saved'), findsOneWidget);
      expect(transport.writes.map((w) => w['module']), ['minutes']);

      await choose('Put to a vote');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Where should we meet?');
      await tester.enterText(fields.at(1), 'Annex');
      await tester.enterText(fields.at(2), 'Hall');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.text('Create poll'));
      expect(transport.pollWrites.single.$1, '/poll/create-poll/committee/');
      // Home's decision figure follows the new poll.
      expect(find.text('Where should we meet?'), findsOneWidget);
      expect(find.text('No votes yet'), findsOneWidget);

      await tap(find.text('Where should we meet?'));
      expect(router.current.path, TmsRoute.workspacePlan.path);
      await tap(find.text('Hall'));
      final (path, body) = transport.pollWrites.last;
      expect(path, '/poll/vote-poll/poll-1/');
      expect(body, {
        'option_ids': ['poll-1-1'],
      });

      // The posted minutes show who read them and turn their job into an
      // action item for that member, once.
      await tap(find.text('Minutes').first);
      expect(find.text('Read by 1 of 6'), findsOneWidget);
      final turn = find.text('Turn 1 job into an action item');
      await tap(turn);
      expect(find.text('1 action item added'), findsOneWidget);
      expect(transport.writes.last['fields'], {
        'title': 'Chinwe to get quotes',
        'owner': 'u-chinwe',
      });
      await tap(find.text('Minutes').first);
      await tap(turn);
      expect(
        find.text('These action items are already on the list.'),
        findsOneWidget,
      );
      expect(transport.writes, hasLength(2));
      await _finish(tester, container);
    },
  );
}
