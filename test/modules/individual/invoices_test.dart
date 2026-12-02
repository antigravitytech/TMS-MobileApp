import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/application/new_invoice.dart';
import 'package:sabi_pipu_tms/modules/individual/data/invoice_documents_repository.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/workspace_writer.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

import 'support/invoice_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('documents map lines, discount and VAT both ways', () {
    const invoice = WorkspaceRecord(
      id: 'i1',
      section: WorkspaceSection.invoices,
      title: 'INV-204',
      person: 'Acme',
      amount: 50000,
    );
    final full = invoiceWithDocument(invoice, {
      'items': [
        {'description': 'Homepage', 'qty': 2, 'rate': 1500.5},
      ],
      'tax_rate': 7.5,
      'discount': '100.00',
      'notes': 'Thanks',
    });
    expect(full.invoiceLines.single.rate, 150050);
    expect(full.invoiceLines.single.quantity, 2);
    expect((full.fields['tax'], full.fields['discount']), ('7.5', '100.00'));
    expect(full.notes, 'Thanks');
    final json = invoiceDocumentJson(full);
    expect(json['number'], 'INV-204');
    expect(json['bill_to_name'], 'Acme');
    expect(json['items'], [
      {'description': 'Homepage', 'qty': 2, 'rate': 1500.5},
    ]);
    expect((json['tax_rate'], json['discount']), (7.5, 100));
  });

  group('live invoices', () {
    late InvoiceTransport transport;
    late ProviderContainer c;

    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      transport = InvoiceTransport();
      c = invoiceContainer(transport);
      final sub = c.listen(individualSpaceProvider('ws'), (_, _) {});
      addTearDown(sub.close);
      await c.read(individualSpaceProvider('ws').future);
    });

    IndividualSpace space() => c.read(individualSpaceProvider('ws').notifier);

    test('a new invoice adds the row then saves its document', () async {
      final number = await c
          .read(newInvoiceProvider('ws'))
          .create('Acme', 9750000);
      expect(number, 'INV-205');
      expect(transport.writes.map((w) => w.$1), [
        '/home/space-action/ws/',
        '/home/save-invoice/ws/i2/',
      ]);
      final add = transport.writes.first.$2! as Map;
      expect(add['module'], 'invoices');
      expect((add['fields'] as Map)['client'], 'Acme');
      expect((add['fields'] as Map)['amount'], '97500.00');
      final doc = transport.writes.last.$2! as Map;
      expect(doc['items'], [
        {'description': 'INV-205', 'qty': 1, 'rate': 97500},
      ]);
      // The saved row keeps its line without a reload.
      final saved = space()
          .section(WorkspaceSection.invoices)
          .firstWhere((i) => i.id == 'i2');
      expect(saved.invoiceLines, hasLength(1));
      expect(transport.reads, 2);
    });

    test('editing an invoice saves its document only', () async {
      final invoice = space().section(WorkspaceSection.invoices).single;
      await space().saveRecord(
        'ws',
        invoice.copyWith(
          invoiceLines: const [InvoiceLine('Logo', 1, 50000)],
          fields: {'tax': '7.5'},
        ),
      );
      expect(transport.writes.single.$1, '/home/save-invoice/ws/i1/');
      expect((transport.writes.single.$2! as Map)['tax_rate'], 7.5);
    });

    test('payments go through the space; other edits are refused', () async {
      final invoice = space().section(WorkspaceSection.invoices).single;
      await space().recordPayment('ws', invoice.id, 20000);
      final pay = transport.writes.single.$2! as Map;
      expect((pay['action'], pay['amount']), ('pay', '200.00'));
      await expectLater(
        space().updateRecord(
          'ws',
          invoice.id,
          (r) => r.copyWith(person: 'Someone else'),
        ),
        throwsA(isA<WorkspaceChangeUnavailable>()),
      );
      expect(transport.writes, hasLength(1));
    });

    test('opening the preview loads the document', () async {
      final invoice = space().section(WorkspaceSection.invoices).single;
      final full = await c
          .read(invoiceDocumentsRepositoryProvider)
          .open('ws', invoice);
      expect(transport.lastGet, '/home/get-invoice/ws/i1/');
      expect(full.invoiceLines.single.description, 'Logo pack');
    });
  });
}
