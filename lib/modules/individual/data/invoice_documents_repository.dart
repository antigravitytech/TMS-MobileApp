import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../workspace/domain/local_workspace.dart';
import 'individual_space_repository.dart' show spaceAmount;

final invoiceDocumentsRepositoryProvider = Provider<InvoiceDocumentsRepository>(
  (ref) {
    if (!ref.watch(environmentProvider).isLive) {
      return const MockInvoiceDocuments();
    }
    return LiveInvoiceDocuments(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  },
);

/// An invoice's document: line items, discount, VAT and notes. The space
/// row holds only the number, client, total and payments.
abstract class InvoiceDocumentsRepository {
  /// [invoice] with its document's lines, discount, VAT and notes.
  Future<WorkspaceRecord> open(String workspaceId, WorkspaceRecord invoice);

  /// Saves [invoice]'s lines, discount, VAT, notes and dates.
  Future<void> save(String workspaceId, WorkspaceRecord invoice);
}

/// Mock invoices already carry their lines in the local record.
class MockInvoiceDocuments implements InvoiceDocumentsRepository {
  const MockInvoiceDocuments();

  @override
  Future<WorkspaceRecord> open(String workspaceId, WorkspaceRecord invoice) =>
      Future.value(invoice);

  @override
  Future<void> save(String workspaceId, WorkspaceRecord invoice) async {}
}

typedef _Json = Map<String, dynamic>;

/// `/home/get-invoice` and `/home/save-invoice`, addressed by the invoice's
/// space item id. The current mobile mapping treats line rates as naira.
class LiveInvoiceDocuments implements InvoiceDocumentsRepository {
  const LiveInvoiceDocuments(this._network, {this.workspace});

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String _path(String action, String workspaceId, String itemId) {
    final ws = workspace;
    if (ws == null || ws.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.unauthorized);
    }
    return '/home/$action/${Uri.encodeComponent(ws.id)}/'
        '${Uri.encodeComponent(itemId)}/';
  }

  @override
  Future<WorkspaceRecord> open(
    String workspaceId,
    WorkspaceRecord invoice,
  ) async {
    final body = accountPayload(
      await _network.get<_Json>(_path('get-invoice', workspaceId, invoice.id)),
    );
    try {
      return invoiceWithDocument(invoice, body);
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<void> save(String workspaceId, WorkspaceRecord invoice) async {
    accountPayload(
      await _network.put<_Json>(
        _path('save-invoice', workspaceId, invoice.id),
        data: invoiceDocumentJson(invoice),
      ),
    );
  }
}

String? _day(DateTime? d) => d?.toIso8601String().split('T').first;

/// The record with the document's lines, discount, VAT and notes.
WorkspaceRecord invoiceWithDocument(
  WorkspaceRecord invoice,
  Map<String, dynamic> doc,
) {
  final tax = doc['tax_rate'] as num? ?? 0;
  final discount = dashboardKobo(doc['discount']);
  return invoice.copyWith(
    notes: doc['notes'] as String? ?? invoice.notes,
    invoiceLines: [
      for (final line in (doc['items'] as List? ?? const []).cast<_Json>())
        InvoiceLine(
          line['description'] as String? ?? '',
          (line['qty'] as num? ?? 1).round(),
          dashboardKobo(line['rate']),
        ),
    ],
    fields: {
      ...invoice.fields,
      if (discount > 0) 'discount': spaceAmount(discount),
      if (tax > 0) 'tax': '$tax',
      if (doc['payment_details'] case final String pay when pay.isNotEmpty)
        'paymentDetails': pay,
    },
  );
}

/// The `save-invoice` body for a record.
Map<String, dynamic> invoiceDocumentJson(WorkspaceRecord invoice) {
  final f = invoice.fields;
  return {
    'number': invoice.title,
    'issue_date': f['issueDate'] ?? _day(DateTime.now()),
    'due_date': _day(invoice.date),
    'bill_to_name': invoice.person,
    'items': [
      for (final line in invoice.invoiceLines)
        {
          'description': line.description,
          'qty': line.quantity,
          'rate': num.parse(spaceAmount(line.rate)),
        },
    ],
    'tax_rate': num.tryParse(f['tax'] ?? '') ?? 0,
    'discount': num.tryParse(f['discount'] ?? '') ?? 0,
    if (invoice.notes.isNotEmpty) 'notes': invoice.notes,
    'payment_details': ?f['paymentDetails'],
  };
}
