import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/authorized_download.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/visitors/application/guest_visits_controller.dart';
import 'package:sabi_pipu_tms/modules/visitors/application/visitor_setup_controller.dart';
import 'package:sabi_pipu_tms/modules/visitors/data/live_guest_visits_repository.dart';
import 'package:sabi_pipu_tms/modules/visitors/data/mock_guest_visits_repository.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/guest_visit.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visit_pass.dart';
import 'package:sabi_pipu_tms/modules/visitors/domain/visitor_setup.dart';

void main() {
  test('the mock log filters, acts and counts groups', () async {
    final repo = MockGuestVisitsRepository(
      MockGuestVisitsStore(),
      scope: 'business',
    );
    final today = todayVisits();
    final visits = await repo.visits(today);
    expect(visits.map((v) => v.guest), contains('Jane Doe'));
    expect(visits.any((v) => v.guest == 'Musa Bello'), isFalse);
    final inside = await repo.visits((
      status: VisitStatus.inBuilding,
      reason: null,
      search: '',
      from: today.from,
      to: today.to,
    ));
    expect(inside, hasLength(3));
    expect((await repo.inBuilding()).people, 4);

    final jane = inside.firstWhere((v) => v.guest == 'Jane Doe');
    final out = await repo.checkOut(jane);
    expect(out.status, VisitStatus.forceCheckedOut);
    expect((await repo.inBuilding()).people, 2);
    expect((await repo.flag(out, true)).flagged, isTrue);

    final csv = utf8.decode(await repo.export(today, ExportFormat.csv));
    expect(csv.split('\n').first, contains('Visitor'));
    await expectLater(
      repo.export(today, ExportFormat.xlsx),
      throwsA(isA<VisitorRefused>()),
    );

    await repo.saveLocation(name: 'Abuja office');
    expect(
      (await repo.locations()).map((l) => l.name),
      contains('Abuja office'),
    );
    final poster = await repo.asset(
      const EntryPoint(id: 'e', slug: 's', url: 'https://x/g/s'),
      EntryAsset.posterA4,
    );
    expect(String.fromCharCodes(poster.take(4)), '%PDF');
  });

  test('settings need hosts when custom and whole-number limits', () {
    expect(
      checkinSettingsError(
        const CheckinSettings(
          reasons: ['Meeting'],
          hostScope: HostScope.custom,
        ),
      ),
      'visitors.checkin.hosts_error',
    );
    expect(
      checkinSettingsError(
        const CheckinSettings(reasons: ['Meeting'], perOrg: 0),
      ),
      'visitors.checkin.limit_error',
    );
    expect(locationError(' '), 'visitors.checkin.location_name_error');
  });

  group('live self check-in', () {
    late _Transport transport;
    late _Download download;
    late LiveGuestVisitsRepository repo;
    setUp(() {
      transport = _Transport();
      download = _Download();
      repo = LiveGuestVisitsRepository(
        transport,
        download,
        workspace: AccountWorkspace.fromJson({
          'id': 'ws',
          'name': 'Acme',
          'kind': 'business',
          'approval_status': 'approved',
        }),
      );
    });

    test('lists visits with the filters and reads the roll call', () async {
      final day = DateTime(2026, 11, 4);
      final visits = await repo.visits((
        status: VisitStatus.inBuilding,
        reason: null,
        search: ' Jane ',
        from: day,
        to: day,
      ));
      expect(transport.queries.single, {
        'date_from': '2026-11-04',
        'date_to': '2026-11-04',
        'status': 'IN_BUILDING',
        'search': 'Jane',
        'page_size': 100,
      });
      expect(visits.single.host, 'Tunde Bakare');
      expect(visits.single.location, 'Lagos HQ');
      final inside = await repo.inBuilding();
      expect(
        (inside.people, inside.visits.single.status),
        (14, VisitStatus.inBuilding),
      );
    });

    test('admin actions and downloads use the documented routes', () async {
      final v = GuestVisit(
        id: 'v1',
        guest: 'Jane',
        checkInAt: DateTime(2026, 11, 4),
        status: VisitStatus.inBuilding,
      );
      await repo.checkOut(v, note: 'Left by side door');
      await repo.flag(v, true);
      await repo.saveLocation(name: 'Lagos HQ', address: 'Marina');
      expect(transport.writes, [
        'POST /guest-checkin/checkout-visit/ws/v1/ {note: Left by side door}',
        'POST /guest-checkin/flag-visit/ws/v1/ {flagged: true, note: }',
        'POST /guest-checkin/create-location/ws/ {name: Lagos HQ, address: Marina}',
      ]);
      await repo.asset(
        const EntryPoint(id: 'e1', slug: 's', url: 'u'),
        EntryAsset.posterLetter,
      );
      expect(
        download.requests.single,
        (
          '/guest-checkin/get-entry-point-poster/ws/e1/',
          {'paper': 'letter'},
        ).toString(),
      );
    });
  });
}

class _Download implements AuthorizedDownload {
  final requests = <String>[];
  @override
  Future<ApiResponse<Uint8List>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requests.add((path, queryParameters).toString());
    return ApiResponse.success(Uint8List.fromList([1, 2, 3]));
  }
}

class _Transport implements NetworkCallsRepository {
  final queries = <Map<String, dynamic>?>[];
  final writes = <String>[];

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
    queries.add(queryParameters);
    final Object body = switch (path) {
      '/guest-checkin/list-visits/ws/' => {
        'items': [
          {
            'id': 'v1',
            'guest_name': 'Jane Doe',
            'party_size': 2,
            'reason_category': 'Meeting',
            'host': {'first_name': 'Tunde', 'last_name': 'Bakare'},
            'location': {'id': 'l1', 'name': 'Lagos HQ'},
            'check_in_at': '2026-11-04T09:45:00Z',
            'check_out_at': null,
            'status': 'IN_BUILDING',
            'flagged': false,
          },
        ],
      },
      '/guest-checkin/in-building/ws/' => {
        'total_people': 14,
        'visit_count': 1,
        'items': [
          {
            'id': 'v1',
            'guest_name': 'Jane Doe',
            'party_size': 2,
            'host_name': 'Tunde Bakare',
            'location_name': 'Lagos HQ',
            'check_in_at': '2026-11-04T09:45:00Z',
            'flagged': false,
          },
        ],
      },
      _ => fail('Unexpected read $path'),
    };
    return ApiResponse<T>.success(body as T);
  }

  ApiResponse<T> _write<T>(String method, String path, Object? data) {
    writes.add('$method $path $data');
    return ApiResponse<T>.success(null);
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
  }) async => _write('POST', path, data);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
