import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/application/individual_space.dart';
import 'package:sabi_pipu_tms/modules/individual/application/invoice_recovery.dart';
import 'package:sabi_pipu_tms/modules/individual/application/new_invoice.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

import 'support/invoice_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final space = individualSpaceProvider('ws');
  final pending = invoiceRecoveryProvider('ws');
  const save = '/home/save-invoice/ws/i2/';
  late InvoiceTransport transport;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    transport = InvoiceTransport()..failDocumentSave = true;
  });

  Future<ProviderContainer> open({String account = 'fixture-account'}) async {
    final container = invoiceContainer(transport, account: account);
    container.listen(space, (_, _) {});
    await container.read(space.future);
    return container;
  }

  Future<void> failAfterRow(ProviderContainer container) async {
    await expectLater(
      container.read(newInvoiceProvider('ws')).create('Acme', 9750000),
      throwsA(
        isA<InvoiceDocumentPending>()
            .having((error) => error.record.id, 'row ID', 'i2')
            .having((error) => error.stored, 'stored', true),
      ),
    );
  }

  test(
    'retry after relaunch uses the same invoice ID, document, and issue date',
    () async {
      final first = await open();
      await failAfterRow(first);
      expect(transport.writes.map((request) => request.$1), [
        '/home/space-action/ws/',
        save,
      ]);
      first.dispose();
      final otherAccount = await open(account: 'another-account');
      expect(await otherAccount.read(pending.future), isEmpty);

      final reopened = await open();
      final savedDraft = (await reopened.read(pending.future)).values.single;
      expect(savedDraft.id, 'i2');
      expect(savedDraft.invoiceLines.single.rate, 9750000);
      expect(savedDraft.fields['issueDate'], isNotEmpty);
      transport.failDocumentSave = false;
      final actions = reopened.read(space.notifier);
      final completed = await Future.wait([
        actions.retryInvoiceDocument('i2'),
        actions.retryInvoiceDocument('i2'),
      ]);
      expect(completed.map((record) => record.id), ['i2', 'i2']);
      expect(transport.writes.map((request) => request.$1), [
        '/home/space-action/ws/',
        save,
        save,
      ]);
      expect(transport.writes[1].$2, transport.writes[2].$2);
      expect(reopened.read(pending).requireValue, isEmpty);
      reopened.dispose();

      final last = await open();
      expect(await last.read(pending.future), isEmpty);
      expect(
        last.read(space.notifier).section(WorkspaceSection.invoices),
        hasLength(2),
      );
    },
  );

  test(
    'retry keeps the server document when the original response was lost',
    () async {
      transport.saveBeforeFailure = true;
      final container = await open();
      await failAfterRow(container);
      final completed = await container
          .read(space.notifier)
          .retryInvoiceDocument('i2');
      expect(transport.lastGet, '/home/get-invoice/ws/i2/');
      expect(transport.writes.map((request) => request.$1), [
        '/home/space-action/ws/',
        save,
      ]);
      expect(completed.invoiceLines, hasLength(1));
      expect(container.read(pending).requireValue, isEmpty);
    },
  );

  test('removing a pending invoice clears the recovery draft', () async {
    final container = await open();
    await failAfterRow(container);
    await container.read(space.notifier).removeRecord('ws', 'i2');
    expect(container.read(pending).requireValue, isEmpty);
    expect(
      container.read(space.notifier).section(WorkspaceSection.invoices),
      hasLength(1),
    );
  });
}
