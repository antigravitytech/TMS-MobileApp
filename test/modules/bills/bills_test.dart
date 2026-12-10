import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/bills/application/bills_controller.dart';
import 'package:sabi_pipu_tms/modules/bills/application/bills_list.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() {
    transport = _Transport();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'fam',
            'name': 'The Adeyemis',
            'kind': 'family',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
  });

  Future<BillsController> load() async {
    final list = c.listen(billsListProvider('fam'), (_, _) {});
    addTearDown(list.close);
    final sum = c.listen(billsSummaryProvider('fam'), (_, _) {});
    addTearDown(sum.close);
    final controller = c.listen(billsControllerProvider('fam'), (_, _) {});
    addTearDown(controller.close);
    await c.read(billsListProvider('fam').future);
    return c.read(billsControllerProvider('fam').notifier);
  }

  test('bills show balances and due dates from the space', () async {
    await load();
    final sum = c.read(billsSummaryProvider('fam'));
    expect(transport.reads, ['/home/get-space/fam/']);
    expect(sum.bills.map((b) => b.title), ['Electricity', 'School fees']);
    // ₦45,000 + ₦300,000 billed; ₦20,000 paid.
    expect(
      (sum.total, sum.paid, sum.outstanding),
      (34500000, 2000000, 32500000),
    );
    final power = sum.bills.first;
    expect(power.outstanding, 2500000);
    expect(power.dueOn, DateTime(2026, 12, 1));
  });

  test('adding a bill sends every field of the Add bill form', () async {
    final bills = await load();
    final outcome = await bills.add(
      name: ' Water ',
      amount: '12,500',
      paid: '2,000.50',
      due: DateTime(2026, 12, 5),
      note: ' Pay the vendor ',
    );
    expect(outcome, BillAddOutcome.added);
    expect(transport.write?.$1, '/home/space-action/fam/');
    expect(transport.write?.$2, {
      'module': 'bills',
      'action': 'add',
      'fields': {
        'title': 'Water',
        'amount': '12500.00',
        'paid': '2000.50',
        'due': '2026-12-05',
        'note': 'Pay the vendor',
      },
    });
  });

  test('a bill without paid, due or note sends paid as zero', () async {
    final bills = await load();
    expect(
      await bills.add(name: 'Light', amount: '9000'),
      BillAddOutcome.added,
    );
    expect(transport.write?.$2, {
      'module': 'bills',
      'action': 'add',
      'fields': {'title': 'Light', 'amount': '9000.00', 'paid': '0.00'},
    });
  });

  test('a bill needs a name, an amount and a paid sum within it', () async {
    final bills = await load();
    for (final (name, amount, paid, outcome) in [
      ('', '5000', '', BillAddOutcome.needName),
      ('Water', '', '', BillAddOutcome.needAmount),
      ('Water', '0', '', BillAddOutcome.needAmount),
      ('Water', 'abc', '', BillAddOutcome.needAmount),
      ('Water', '5000', '6000', BillAddOutcome.invalidPaid),
      ('Water', '5000', '-1', BillAddOutcome.invalidPaid),
    ]) {
      expect(await bills.add(name: name, amount: amount, paid: paid), outcome);
    }
    expect(transport.write, isNull);
  });

  test('a payment is recorded and the balance updates', () async {
    final bills = await load();
    final power = c.read(billsSummaryProvider('fam')).bills.first;
    transport.paid = '45000.00';
    expect(await bills.payKobo(power, 2500000), isTrue);
    expect(transport.write?.$2, {
      'module': 'bills',
      'action': 'pay',
      'item': 'b1',
      'amount': '25000.00',
    });
    final after = c.read(billsSummaryProvider('fam')).bills.first;
    expect(after.settled, isTrue);
  });

  test('another workspace is refused before any request', () async {
    c.dispose();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'studio',
            'name': 'Studio',
            'kind': 'individual',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
    final sub = c.listen(billsListProvider('fam'), (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(billsListProvider('fam').future),
      throwsA(isA<AccountFailure>()),
    );
    expect(transport.reads, isEmpty);
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  (String, Object?)? write;
  String paid = '20000.00';

  Map<String, dynamic> _space() => {
    'kind': 'family',
    'modules': [
      {
        'type': 'money',
        'key': 'bills',
        'items': [
          {
            'id': 'b1',
            'title': 'Electricity',
            'amount': '45000.00',
            'paid': paid,
            'due': '2026-12-01',
          },
          {
            'id': 'b2',
            'title': 'School fees',
            'amount': '300000.00',
            'paid': '0',
          },
        ],
      },
      {'type': 'checklist', 'key': 'chores', 'items': <Object>[]},
    ],
  };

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
    reads.add(path);
    return ApiResponse<T>.success(_space() as T);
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
    write = (path, data);
    return ApiResponse<T>.success(_space() as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
