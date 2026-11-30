import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/live_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/data/mock_admin_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';

void main() {
  // Monday 30 November 2026.
  final monday = DateTime(2026, 11, 30, 8);

  test('routine dates follow the frequency and due time', () {
    expect(
      routineDates(
        const Routine(title: 'Stand-up', dueTime: '09:30'),
        DateTime(2026, 12, 4),
      ),
      [
        DateTime(2026, 12, 4, 9, 30),
        DateTime(2026, 12, 7, 9, 30),
        DateTime(2026, 12, 8, 9, 30),
      ],
    );
    expect(
      routineDates(
        const Routine(
          title: 'Weekly',
          frequency: RoutineFrequency.weekly,
          weekday: 'Friday',
        ),
        monday,
        count: 2,
      ),
      [DateTime(2026, 12, 4, 17), DateTime(2026, 12, 11, 17)],
    );
    expect(
      routineDates(
        const Routine(
          title: 'Monthly',
          frequency: RoutineFrequency.monthly,
          weekday: 'Monday',
        ),
        DateTime(2026, 12, 8),
        count: 1,
      ),
      [DateTime(2027, 1, 4, 17)],
    );
  });

  test('mock routine dates cover the active routines', () async {
    final repo = MockAdminRepository(MockAdminStore(), me: 'Chioma Okafor');
    final routines = await repo.routines();
    final dates = await repo.myRoutineDates();
    final active = routines.where((r) => r.active).map((r) => r.id).toSet();
    expect(dates, isNotEmpty);
    expect(dates.map((d) => d.routineId).toSet(), active);
  });

  test('live routine dates read today, catch-ups and the next one', () async {
    final repo = LiveAdminRepository(
      _Transport(),
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Acme',
        'kind': 'business',
        'approval_status': 'approved',
      }),
    );
    final dates = await repo.myRoutineDates();
    expect(
      [for (final d in dates) (d.title, d.at, d.overdue, d.kind)],
      [
        ('Daily update', DateTime(2026, 11, 30, 17), false, RoutineKind.report),
        ('Daily update', DateTime(2026, 11, 27, 17), true, RoutineKind.report),
        ('Daily update', DateTime(2026, 12, 1, 17), false, RoutineKind.report),
        ('Stock count', DateTime(2026, 12, 4, 9), false, RoutineKind.task),
      ],
    );
  });
}

class _Transport implements NetworkCallsRepository {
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
    expect(path, '/routine/list-my-routines/ws/');
    return ApiResponse<T>.success(
      [
            {
              'routine': {
                'id': 'r1',
                'title': 'Daily update',
                'kind': 'report',
                'frequency': 'weekdays',
                'due_time': '17:00',
              },
              'current_occurrence': {
                'date': '2026-11-30',
                'state': 'open',
                'can_log': true,
                'log': null,
              },
              'catch_up_dates': ['2026-11-27'],
              'next_occurrence': '2026-12-01',
            },
            {
              'routine': {
                'id': 'r2',
                'title': 'Stock count',
                'kind': 'task',
                'frequency': 'weekly',
                'due_time': '09:00',
              },
              // Already logged today, so only the next one shows.
              'current_occurrence': {
                'date': '2026-11-30',
                'state': 'done',
                'log': {'id': 'l1'},
              },
              'catch_up_dates': <String>[],
              'next_occurrence': '2026-12-04',
            },
          ]
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
