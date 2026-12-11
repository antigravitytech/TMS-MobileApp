import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/church/application/church_controller.dart';
import 'package:sabi_pipu_tms/modules/church/application/church_notices.dart';
import 'package:sabi_pipu_tms/modules/church/application/church_services.dart';
import 'package:sabi_pipu_tms/modules/church/domain/church_care.dart';
import 'package:sabi_pipu_tms/modules/church/domain/church_giving.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _church = AccountWorkspace.fromJson({
  'id': 'church',
  'kind': 'specials',
  'subtype': 'church',
  'name': 'Fixture chapel',
  'approval_status': 'approved',
});
const _member = Account(
  id: 'u-me',
  email: 'church@example.test',
  firstName: 'Fixture',
  lastName: 'Member',
  verified: true,
);

class _FixtureAuth extends MockAuthRepository {
  const _FixtureAuth();

  @override
  Future<Account?> restore() async => _member;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  test('prayers read who prayed and who wrote them', () {
    final row = churchPrayerRecord({
      'id': 'p-1',
      'text': 'Travel mercies',
      'by_id': 'u-me',
      'prayed_by': ['u-dayo', 'u-me'],
    })!;
    expect(row.fields['praying'], '2');
    final mine = resolveChurchPrayer(row, {'u-me': 'Fixture Member'}, 'u-me');
    expect(mine.person, 'Fixture Member');
    expect(mine.flag('mine'), isTrue);
    expect(mine.flag('iPray'), isTrue);

    final theirs = resolveChurchPrayer(row, const {}, 'u-ada');
    expect(theirs.flag('mine'), isFalse);
    expect(theirs.flag('iPray'), isFalse);

    final hidden = resolveChurchPrayer(
      churchPrayerRecord({
        'id': 'p-2',
        'text': 'Exams',
        'by_id': 'u-me',
        'anonymous': true,
        'answered': true,
        'testimony': 'Passed!',
      })!,
      {'u-me': 'Fixture Member'},
      'u-me',
    );
    expect(hidden.person, isEmpty);
    expect(hidden.status, WorkspaceStatus.done);
    expect(hidden.notes, 'Passed!');
  });

  test('first-timers keep their contacts and follow-up notes', () {
    final record = churchFirstTimerRecord(
      {
        'id': 'ft-1',
        'name': 'Kunle',
        'phone': '0803',
        'email': 'kunle@example.test',
        'came_with': 'Ada',
        'first_visit': '2026-11-15',
        'stage': 'visited',
        'follow_up_id': 'u-dayo',
        'notes': [
          {'at': '2026-11-16T10:00:00Z', 'text': 'Called him', 'by_id': 'u-me'},
          {'at': '2026-11-17T10:00:00Z', 'text': ''},
        ],
      },
      {'u-dayo': 'Dayo Bello'},
    )!;
    expect(record.fields['stage'], '2');
    expect(record.fields['followsUp'], 'Dayo Bello');
    expect(record.fields['phone'], '0803');
    expect(record.fields['cameWith'], 'Ada');
    final notes = firstTimerNotes(record);
    expect(notes.single.text, 'Called him');
    expect(notes.single.byId, 'u-me');
    expect(notes.single.at, DateTime.utc(2026, 11, 16, 10).toLocal());
  });

  test('gifts name the member who gave and count this month', () {
    final now = DateTime.now();
    final gifts = [
      parseChurchGift({
        'id': 'g-1',
        'fund_id': 'f-1',
        'amount': 500,
        'method': 'card',
        'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-01',
        'member_id': 'u-dayo',
        'note': 'Thanksgiving',
      })!,
      parseChurchGift({
        'id': 'g-2',
        'fund_id': 'f-1',
        'amount': 200,
        'date': '2020-01-05',
        'name': 'Visitor',
      })!,
    ];
    expect(gifts.first.memberId, 'u-dayo');
    expect(gifts.first.note, 'Thanksgiving');
    final fund = ChurchFund.parse({
      'id': 'f-1',
      'name': 'Building',
      'kind': 'project',
      'target': 10000,
      'deadline': '2027-06-30',
    })!;
    final record = fund.toRecord(gifts, {'u-dayo': 'Dayo Bello'});
    expect(record.fields['kind'], 'project');
    expect(record.date, DateTime(2027, 6, 30));
    expect(record.paid, 70000);
    expect(record.fields['month'], '50000');
    expect(record.entries.map((e) => e.name), ['Dayo Bello', 'Visitor']);
    expect(record.entries.first.method, 'card');
  });

  test('church notices load, post and remove through the space API', () async {
    final transport = _NoticesTransport();
    final container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const _FixtureAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [_church]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    addTearDown(container.dispose);
    container.read(accountSessionProvider.notifier).update(_member);
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    final provider = churchNoticesProvider(_church.id);
    container.listen(provider, (_, _) {});

    expect((await container.read(provider.future)).single.title, 'Welcome');
    final notices = container.read(provider.notifier);
    await expectLater(notices.post(' a '), throwsA(ChurchInputError.text));
    expect(transport.writes, isEmpty);

    await notices.post('  Harvest on Sunday  ');
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'add',
      'fields': {'title': 'Harvest on Sunday'},
    });
    final posted = container.read(provider).requireValue;
    expect(posted.map((n) => n.title), ['Harvest on Sunday', 'Welcome']);

    await notices.remove(posted.last);
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'remove',
      'item': 'n-1',
    });
    expect(
      container.read(provider).requireValue.single.title,
      isNot('Welcome'),
    );
  });
}

class _NoticesTransport implements NetworkCallsRepository {
  final writes = <Map<String, dynamic>>[];
  final notices = <Map<String, dynamic>>[
    {'id': 'n-1', 'text': 'Welcome', 'at': '2026-12-01T09:00:00Z'},
  ];

  Map<String, dynamic> get _space => {
    'modules': [
      {'key': 'notices', 'items': notices},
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
    ProgressCallback? onReceiveProgress,
  }) async {
    expectSync(path, '/home/get-space/church/');
    return ApiResponse.success(_space as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    expectSync(path, '/home/space-action/church/');
    final body = Map<String, dynamic>.from(data as Map);
    writes.add(body);
    switch (body['action']) {
      case 'add':
        notices.add({
          'id': 'n-${notices.length + 1}',
          'text': (body['fields'] as Map)['title'],
          'at': '2026-12-10T09:00:00Z',
        });
      case 'remove':
        notices.removeWhere((n) => n['id'] == body['item']);
    }
    return ApiResponse.success(_space as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
