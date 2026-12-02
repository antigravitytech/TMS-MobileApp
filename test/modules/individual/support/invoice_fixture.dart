import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';

ProviderContainer invoiceContainer(
  InvoiceTransport transport, {
  String account = 'fixture-account',
}) {
  final container = ProviderContainer.test(
    overrides: [
      environmentProvider.overrideWithValue(
        const AppEnvironment(
          source: DataSource.live,
          apiBaseUrl: 'https://fixture.example.test',
        ),
      ),
      networkCallsRepositoryProvider.overrideWithValue(transport),
      activeLiveWorkspaceProvider.overrideWithValue(
        AccountWorkspace.fromJson({
          'id': 'ws',
          'name': 'Studio',
          'kind': 'individual',
          'approval_status': 'approved',
        }),
      ),
    ],
  );
  container
      .read(accountSessionProvider.notifier)
      .update(
        Account(
          id: account,
          email: 'fixture@example.test',
          firstName: 'Ari',
          lastName: 'Lee',
          verified: true,
        ),
      );
  return container;
}

Map<String, dynamic> _space({bool withNew = false}) => {
  'kind': 'individual',
  'modules': [
    {
      'type': 'money',
      'key': 'invoices',
      'items': [
        {
          'id': 'i1',
          'title': 'INV-204',
          'client': 'Acme',
          'amount': '500.00',
          'paid': '0',
        },
        if (withNew)
          {
            'id': 'i2',
            'title': 'INV-205',
            'client': 'Acme',
            'amount': '97500.00',
            'paid': '0',
          },
      ],
    },
    {
      'type': 'people',
      'key': 'clients',
      'items': [
        {'id': 'c1', 'title': 'Acme', 'status': 'open'},
      ],
    },
  ],
};

class InvoiceTransport implements NetworkCallsRepository {
  final writes = <(String, Object?)>[];
  var reads = 0;
  String? lastGet;
  bool created = false, failDocumentSave = false, saveBeforeFailure = false;
  Map<String, dynamic>? savedDocument;

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    reads++;
    lastGet = path;
    if (path == '/home/get-invoice/ws/i2/' && savedDocument == null) {
      return ApiResponse<T>.error(
        'Missing document',
        failureType: NetworkFailureType.notFound,
      );
    }
    final Object body = switch (path) {
      '/home/get-space/ws/' => _space(withNew: created),
      '/home/get-invoice/ws/i1/' => {
        'items': [
          {'description': 'Logo pack', 'qty': 1, 'rate': 500},
        ],
        'tax_rate': 0,
        'discount': 0,
      },
      '/home/get-invoice/ws/i2/' => savedDocument!,
      _ => {'items': []},
    };
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    writes.add((path, data));
    final action = (data! as Map)['action'];
    if (action == 'add') created = true;
    if (action == 'remove') created = false;
    return ApiResponse<T>.success(_space(withNew: created) as T);
  }

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async {
    writes.add((path, data));
    final document = <String, dynamic>{...data! as Map};
    if (path == '/home/save-invoice/ws/i2/' &&
        (!failDocumentSave || saveBeforeFailure)) {
      savedDocument = document;
    }
    if (failDocumentSave) {
      return ApiResponse<T>.error(
        'Connection lost',
        failureType: NetworkFailureType.connection,
      );
    }
    return ApiResponse<T>.success(document as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
