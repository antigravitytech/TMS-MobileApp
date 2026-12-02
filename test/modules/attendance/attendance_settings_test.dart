import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/attendance/application/attendance_settings_controller.dart';
import 'package:sabi_pipu_tms/modules/attendance/data/attendance_settings_repository.dart';
import 'package:sabi_pipu_tms/modules/attendance/domain/attendance.dart';
import 'package:sabi_pipu_tms/modules/attendance/domain/attendance_settings.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';

void main() {
  test('edits copy the document and keep fields the app does not show', () {
    final s = AttendanceSettings({
      'enabled': true,
      'country': 'NG',
      'schedule': {'mode': 'strict', 'start': '09:00', 'end': '17:00'},
      'exempt': [
        {'id': 'u1', 'name': 'Ada'},
      ],
      'can_edit': true,
    });
    final next = s.setSchedule('start', '08:30');
    expect(s.start, '09:00');
    expect(next.start, '08:30');
    // Strict mode keeps one time for each window.
    expect(next.startUntil, '08:30');
    expect(next.toRequest(), {
      'enabled': true,
      'country': 'NG',
      'schedule': {
        'mode': 'strict',
        'start': '08:30',
        'end': '17:00',
        'start_until': '08:30',
        'end_until': '17:00',
      },
      'exempt_ids': ['u1'],
    });
  });

  test('validation mirrors the server checks', () async {
    final s = await MockAttendanceSettingsRepository().load();
    expect(attendanceSettingsError(s), isNull);
    expect(
      attendanceSettingsError(s.setSchedule('working_days', <String>[])),
      'attendance.settings.need_day',
    );
    expect(
      attendanceSettingsError(s.setSchedule('end', '08:00')),
      'attendance.settings.end_before_start',
    );
    expect(
      attendanceSettingsError(s.setSchedule('start_until', '08:00')),
      'attendance.settings.window_order',
    );
    expect(
      attendanceSettingsError(s.setSchedule('absent_after', '08:00')),
      'attendance.settings.absent_order',
    );
    expect(
      attendanceSettingsError(s.removeFrom('locations', 'loc-1')),
      'attendance.settings.need_location',
    );
    expect(
      attendanceSettingsError(
        s.set('wifi_enabled', true).removeFrom('networks', 'net-1'),
      ),
      'attendance.settings.need_network',
    );
    expect(validIp('102.89.4.17'), isTrue);
    expect(validIp('10.0.0.0/8'), isTrue);
    expect(validIp('2001:db8::1'), isTrue);
    expect(validIp('2001:db8::/32'), isTrue);
    expect(validIp('10.0.0.0/33'), isFalse);
    expect(validIp('300.1.1.1'), isFalse);
    expect(validIp('office'), isFalse);
  });

  test('offices, exemptions and lateness contacts edit the document', () async {
    final s = await MockAttendanceSettingsRepository().load();
    final added = s.upsert('locations', {
      'id': 'new-1',
      'name': 'Annex',
      'address': null,
      'radius_m': 300,
      'kind': 'point',
      'points': <Object>[],
      'center': {'lat': 6.44, 'lng': 3.47},
    });
    expect(added.locations.map((l) => (l.name, l.radius)), [
      ('Head office', 150),
      ('Annex', 300),
    ]);
    // Editing keeps the fields the sheet didn't send, such as the centre.
    final moved = added.upsert('locations', {
      'id': 'loc-1',
      'name': 'HQ',
      'radius_m': 100,
    });
    final hq = (moved.doc['locations'] as List).first as Map;
    expect(hq['center'], {'lat': 6.4281, 'lng': 3.4219});
    expect(moved.locations.first.name, 'HQ');

    final exempt = s.setExempt([(id: 'u1', name: 'Ada Obi')]);
    expect(exempt.exempt, [(id: 'u1', name: 'Ada Obi')]);
    expect(exempt.toRequest()['exempt_ids'], ['u1']);
    final told = s.setLateness('notify_ids', ['u2']);
    expect(told.notifyIds, ['u2']);
    expect((told.toRequest()['lateness'] as Map)['notify_ids'], ['u2']);
  });

  test('mock settings save for the session without the network', () async {
    final c = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock contacted network'),
        ),
      ],
    );
    final sub = c.listen(attendanceSettingsProvider, (_, _) {});
    addTearDown(sub.close);
    final s = await c.read(attendanceSettingsProvider.future);
    final holiday = s.holidays.first;
    await c
        .read(attendanceSettingsProvider.notifier)
        .save(s.updateIn('holidays', holiday.id, 'observed', false));
    final saved = c.read(attendanceSettingsProvider).requireValue;
    expect(saved.holidays.first.observed, isFalse);
    expect(saved.canEdit, isTrue);
    // Put it back for the other tests in this run.
    await c.read(attendanceSettingsProvider.notifier).save(s);
  });

  group('live settings', () {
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
              'id': 'ws',
              'name': 'Fixture Company',
              'kind': 'business',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
    });

    test('loads, then saves the whole document with exempt ids', () async {
      final repo = c.read(attendanceSettingsRepositoryProvider);
      final s = await repo.load();
      expect(transport.reads, ['/attendance/get-settings/ws/']);
      expect(s.flexible, isFalse);
      expect(s.days, {'Monday', 'Friday'});
      await repo.save(s.setLateness('max_late', 3));
      expect(transport.writes.single.$1, '/attendance/update-settings/ws/');
      final body = transport.writes.single.$2! as Map;
      expect(body['exempt_ids'], ['u7']);
      expect(body.containsKey('exempt'), isFalse);
      expect(body.containsKey('can_edit'), isFalse);
      expect((body['lateness'] as Map)['max_late'], 3);
      expect(body['timezone'], 'Africa/Lagos');
    });

    test('a 422 carries the server sentence', () async {
      final repo = c.read(attendanceSettingsRepositoryProvider);
      final s = await repo.load();
      transport.refuse = true;
      await expectLater(
        repo.save(s),
        throwsA(
          isA<AttendanceRefused>().having(
            (e) => e.detail,
            'detail',
            'Add at least one location.',
          ),
        ),
      );
    });
  });
}

Map<String, dynamic> get _settings => {
  'enabled': true,
  'geofence_enabled': false,
  'wifi_enabled': false,
  'require': 'any',
  'locations': <Object>[],
  'networks': <Object>[],
  'schedule': {
    'mode': 'strict',
    'start': '09:00',
    'start_until': '09:00',
    'end': '17:00',
    'end_until': '17:00',
    'early_minutes': 30,
    'grace_minutes': 5,
    'absent_after': '12:00',
    'working_days': ['Monday', 'Friday'],
  },
  'lateness': {
    'enabled': true,
    'max_late': 5,
    'period': 'month',
    'notify_ids': <String>[],
    'notify_line_manager': true,
  },
  'holidays': <Object>[],
  'exempt': [
    {
      'id': 'u7',
      'user': {'id': 'u7'},
    },
  ],
  'country': 'NG',
  'timezone': 'Africa/Lagos',
  'can_edit': true,
};

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final writes = <(String, Object?)>[];
  var refuse = false;

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    reads.add(path);
    return ApiResponse<T>.success(_settings as T);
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
    if (refuse) {
      return ApiResponse<T>.error(
        'refused',
        statusCode: 422,
        failureType: NetworkFailureType.validation,
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 422,
          data: {'detail': 'Add at least one location.'},
        ),
      );
    }
    writes.add((path, data));
    return ApiResponse<T>.success(
      <String, dynamic>{..._settings, ...?data as Map<String, dynamic>?} as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
