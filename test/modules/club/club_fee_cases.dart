part of 'live_club_sessions_test.dart';

void _testFees(
  (ProviderContainer, _SpaceTransport, EnglishCatalog) Function() fixture,
) {
  test(
    'adds a fee per member and reconciles a lost payment response',
    () async {
      final (container, transport, _) = fixture();
      final provider = clubSpaceProvider(_club.id);
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      const ada = (id: 'u-ada', name: 'Ada Obi', detail: '', photo: null);
      const jo = (id: 'u-jo', name: 'Jo Obi', detail: '', photo: null);

      final actions = container.read(provider.notifier);
      await expectLater(
        actions.addFee(const [], amount: '100'),
        throwsA(ClubFeeInputError.member),
      );
      await expectLater(
        actions.addFee(const [ada], amount: '0'),
        throwsA(ClubFeeInputError.amount),
      );
      await expectLater(
        actions.addFee(const [ada], amount: '100', paid: '150'),
        throwsA(ClubFeeInputError.paid),
      );
      expect(transport.writes, isEmpty);
      await actions.addFee(
        const [ada, jo, ada],
        amount: '100.50',
        paid: '',
        due: DateTime(2026, 12, 31),
        note: ' Season fee ',
      );
      expect(transport.writes, [
        for (final (id, name) in [('u-ada', 'Ada Obi'), ('u-jo', 'Jo Obi')])
          {
            'module': 'fees',
            'action': 'add',
            'fields': {
              'title': name,
              'member': id,
              'amount': '100.50',
              'paid': '0.00',
              'due': '2026-12-31',
              'note': 'Season fee',
            },
          },
      ]);
      final fee = container
          .read(provider)
          .requireValue
          .workspace
          .items(WorkspaceSection.fees)
          .first;
      expect(fee.outstanding, 10050);

      transport.losePaymentResponse = true;
      await expectLater(
        actions.payFee(fee, 5025),
        throwsA(isA<AccountFailure>()),
      );
      expect(transport.writes.last, {
        'action': 'pay',
        'module': 'fees',
        'item': fee.id,
        'amount': '50.25',
      });
      final refreshed = (await container.read(
        provider.future,
      )).workspace.items(WorkspaceSection.fees).first;
      expect(refreshed.paid, 5025);
      await expectLater(
        container.read(provider.notifier).payFee(fee, 5025),
        throwsA(ClubFeeInputError.balanceChanged),
      );
      expect(transport.writes, hasLength(3));
    },
  );

  testWidgets('records a member fee from Quick add, then a part-payment', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    final tap = await _startHome(tester, container, catalog);

    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Record a fee'));
    final save = find.widgetWithText(TmsButton, 'Add member fee');
    await tap(save);
    expect(find.text('Pick at least one member.'), findsOneWidget);
    await tap(find.text('Pick members'));
    await tap(find.text('Ada Obi'));
    await tap(find.text('Done'));
    await tester.enterText(find.byType(TextField).first, '100.50');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap(save);
    expect(transport.fees.single['member'], 'u-ada');
    expect(find.text('Fee added'), findsOneWidget);

    await tap(find.textContaining('1 owing'));
    expect(find.text('Ada Obi'), findsOneWidget);
    await tap(find.text('Record payment'));
    await tap(find.text('Half ₦50.25'));
    await tap(find.text('Record ₦50.25'));
    expect(transport.fees.single['paid'], '50.25');

    await tap(find.text('Overview'));
    expect(find.textContaining('1 owing'), findsOneWidget);
  });
}
