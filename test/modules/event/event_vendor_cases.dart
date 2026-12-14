part of 'live_event_test.dart';

void _testVendors(
  (ProviderContainer, _EventTransport, EnglishCatalog) Function() fixture,
) {
  test(
    'saves vendor details, reloads a lost payment, and removes via vendor-action',
    () async {
      final (container, transport, _) = fixture();
      final provider = eventVendorBoardProvider(_event.id);
      container.listen(accountWorkspacesProvider, (_, _) {});
      await container.read(accountWorkspacesProvider.future);
      container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final board = container.read(provider.notifier);
      final draft = (
        name: '  Kitchen  ',
        category: 'catering',
        status: 'booked',
        contact: 'Ada',
        phone: '',
        email: '',
        quote: '1,200.50',
        due: DateTime(2026, 12, 1),
        arrival: '12:30',
        notes: 'Dinner',
        rating: '5',
      );
      await board.save(draft);
      expect(transport.vendorWrites.single, {
        'id': null,
        'name': 'Kitchen',
        'category': 'catering',
        'status': 'booked',
        'contact_name': 'Ada',
        'phone': null,
        'email': null,
        'quote': 1200.5,
        'next_due': '2026-12-01',
        'arrival_time': '12:30',
        'notes': 'Dinner',
        'rating': 5,
      });
      WorkspaceRecord vendor() => container
          .read(provider)
          .requireValue
          .snapshot
          .workspace
          .items(WorkspaceSection.vendors)
          .single;
      final quote = vendor();
      await expectLater(
        board.pay(quote, '1200.51', ''),
        throwsA(EventVendorError.payment),
      );
      expect(transport.vendorWrites, hasLength(1));

      transport.loseVendorPaymentResponse = true;
      await expectLater(
        board.pay(quote, '50.25', ' Deposit '),
        throwsA(isA<AccountFailure>()),
      );
      expect(transport.vendorWrites.last, {
        'action': 'pay',
        'vendor_id': 'v-1',
        'amount': 50.25,
        'note': 'Deposit',
      });
      expect(vendor().paid, 5025);
      expect(vendor().outstanding, 115025);
      await expectLater(
        board.pay(quote, '50.25', ''),
        throwsA(EventVendorError.changed),
      );
      expect(transport.vendorWrites, hasLength(2));

      await board.save((
        name: 'Kitchen',
        category: 'catering',
        status: 'cancelled',
        contact: 'Ada',
        phone: '',
        email: '',
        quote: '1200.50',
        due: null,
        arrival: '',
        notes: 'Dinner',
        rating: '5',
      ), original: vendor());
      expect(transport.vendorWrites.last, containsPair('id', 'v-1'));
      expect(transport.vendorWrites.last, containsPair('status', 'cancelled'));
      await board.remove(vendor());
      expect(transport.vendorWrites.last, {
        'action': 'delete',
        'vendor_id': 'v-1',
      });
      expect(transport.vendors, isEmpty);
    },
  );

  testWidgets('opens vendors from Quick add and records an explicit payment', (
    tester,
  ) async {
    final (container, transport, catalog) = fixture();
    if (tester.binding is AutomatedTestWidgetsFlutterBinding) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
    } else {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    transport.vendors.add({
      'id': 'v-1',
      'name': 'Kitchen',
      'status': 'enquiry',
      'category': 'catering',
      'quote': 1200.5,
      'payments': <Map<String, dynamic>>[],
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
    await tap(find.byTooltip('Quick add'));
    await tap(find.text('Pay a vendor'));
    expect(find.text('Kitchen'), findsOneWidget);
    await tap(find.widgetWithText(TextButton, 'Record payment'));
    expect(find.text('Payment to Kitchen'), findsOneWidget);
    expect(transport.vendorWrites, isEmpty);
    final amount = find.widgetWithText(TextField, '1200.50');
    expect(amount, findsOneWidget, reason: 'prefilled with what is left');
    await tester.enterText(amount, '20.25');
    await tester.enterText(find.byType(TextField).last, 'Deposit');
    await tap(find.widgetWithText(TmsButton, 'Record payment'));
    expect(transport.vendorWrites.single, {
      'action': 'pay',
      'vendor_id': 'v-1',
      'amount': 20.25,
      'note': 'Deposit',
    });
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Vendor details'));
    expect(find.text('Edit vendor'), findsOneWidget);
    expect(find.text('Payment history'), findsOneWidget);
    expect(find.text('Deposit'), findsOneWidget);
    Navigator.pop(tester.element(find.text('Edit vendor')));
    await tester.pumpAndSettle();

    await tap(find.widgetWithText(DesignButton, 'Add vendor'));
    expect(find.text('Add a vendor'), findsOneWidget);
    await tap(find.widgetWithText(TmsButton, 'Save vendor'));
    expect(find.text('Enter the vendor’s name.'), findsOneWidget);
    expect(transport.vendorWrites, hasLength(1));
    await tester.enterText(
      find.widgetWithText(TmsTextField, 'Business name'),
      'Sweet Cakes',
    );
    await tap(find.text('Cake'));
    await tester.enterText(
      find.widgetWithText(TmsTextField, 'Contact person'),
      'Bisi',
    );
    await tester.enterText(
      find.widgetWithText(TmsTextField, 'Quoted price (₦)'),
      '150000',
    );
    await tap(find.byTooltip('4 stars'));
    await tester.enterText(
      find.widgetWithText(TmsTextField, 'What they’re providing'),
      'Three tiers',
    );
    await tap(find.widgetWithText(TmsButton, 'Save vendor'));
    expect(transport.vendorWrites.last, {
      'id': null,
      'name': 'Sweet Cakes',
      'category': 'cake',
      'status': 'enquiry',
      'contact_name': 'Bisi',
      'phone': null,
      'email': null,
      'quote': 150000,
      'next_due': null,
      'arrival_time': null,
      'notes': 'Three tiers',
      'rating': 4,
    });
    expect(find.text('Vendor saved'), findsOneWidget);
    // The list shows every vendor with its stage.
    expect(find.text('Sweet Cakes'), findsOneWidget);
    expect(find.text('Enquiry'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
