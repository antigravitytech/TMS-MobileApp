part of 'live_club_sessions_test.dart';

void _testFees(
  (ProviderContainer, _SpaceTransport, EnglishCatalog) Function() fixture,
) {
  test('posts decimal naira and reconciles a lost payment response', () async {
    final (container, transport, _) = fixture();
    final provider = clubSpaceProvider(_club.id);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);

    final actions = container.read(provider.notifier);
    await expectLater(
      actions.addFee(' Ada ', '0'),
      throwsA(ClubFeeInputError.amount),
    );
    expect(transport.writes, isEmpty);
    await actions.addFee(' Ada ', '100.50');
    expect(transport.writes.single, {
      'module': 'fees',
      'action': 'add',
      'fields': {'title': 'Ada', 'amount': '100.50'},
    });
    final fee = container
        .read(provider)
        .requireValue
        .workspace
        .items(WorkspaceSection.fees)
        .single;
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
    )).workspace.items(WorkspaceSection.fees).single;
    expect(refreshed.paid, 5025);
    await expectLater(
      container.read(provider.notifier).payFee(fee, 5025),
      throwsA(ClubFeeInputError.balanceChanged),
    );
    expect(transport.writes, hasLength(2));
  });

  testWidgets('opens Fees from Home and records a part-payment', (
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
    await tap(find.text('Record a fee'));
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'Ada');
    await tester.enterText(fields.last, '100.50');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(transport.fees.single['title'], 'Ada');

    await tap(find.textContaining('1 owing'));
    expect(find.text('Ada'), findsOneWidget);
    await tap(find.text('Record payment'));
    expect(find.text('Paid with'), findsNothing);
    await tap(find.text('Half ₦50.25'));
    await tap(find.text('Record ₦50.25'));
    expect(transport.fees.single['paid'], '50.25');
    expect(find.text('Ada'), findsOneWidget);

    await tap(find.byTooltip('Back'));
    expect(find.textContaining('1 owing'), findsOneWidget);
  });
}
