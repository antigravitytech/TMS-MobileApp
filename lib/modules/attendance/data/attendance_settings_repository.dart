import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/attendance.dart';
import '../domain/attendance_settings.dart';

final attendanceSettingsRepositoryProvider =
    Provider<AttendanceSettingsRepository>((ref) {
      if (ref.watch(environmentProvider).isLive) {
        return LiveAttendanceSettingsRepository(
          ref.watch(networkCallsRepositoryProvider),
          workspace: ref.watch(activeLiveWorkspaceProvider),
        );
      }
      return MockAttendanceSettingsRepository();
    });

/// The workspace's clock-in rules, for owners and admins.
abstract class AttendanceSettingsRepository {
  Future<AttendanceSettings> load();

  /// Saves the whole document and returns the server's fresh copy.
  Future<AttendanceSettings> save(AttendanceSettings settings);
}

class LiveAttendanceSettingsRepository implements AttendanceSettingsRepository {
  const LiveAttendanceSettingsRepository(this._network, {this.workspace});
  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  AttendanceSettings _read(ApiResponse<Map<String, dynamic>> r) {
    if (!r.isSuccess && const {403, 422}.contains(r.statusCode)) {
      final body = r.response?.data;
      if (body is Map && body['detail'] is String) {
        throw AttendanceRefused(body['detail'] as String);
      }
    }
    return AttendanceSettings(accountPayload(r));
  }

  @override
  Future<AttendanceSettings> load() async => _read(
    await _network.get<Map<String, dynamic>>('/attendance/get-settings/$_ws/'),
  );

  @override
  Future<AttendanceSettings> save(AttendanceSettings settings) async => _read(
    await _network.put<Map<String, dynamic>>(
      '/attendance/update-settings/$_ws/',
      data: settings.toRequest(),
    ),
  );
}

/// The documented sample settings, kept for the session.
class MockAttendanceSettingsRepository implements AttendanceSettingsRepository {
  static AttendanceSettings? _saved;

  @override
  Future<AttendanceSettings> load() async => _saved ??= AttendanceSettings({
    'enabled': true,
    'geofence_enabled': true,
    'wifi_enabled': false,
    'require': 'any',
    'locations': [
      {
        'id': 'loc-1',
        'name': 'Head office',
        'address': '1 Adeola Odeku St, Victoria Island, Lagos',
        'kind': 'point',
        'center': {'lat': 6.4281, 'lng': 3.4219},
        'radius_m': 150,
        'points': <Object>[],
      },
    ],
    'networks': [
      {
        'id': 'net-1',
        'name': 'Acme Staff',
        'ip_addresses': ['102.89.4.17'],
      },
    ],
    'schedule': {
      'mode': 'flexible',
      'start': '09:00',
      'start_until': '09:30',
      'end': '17:00',
      'end_until': '18:00',
      'early_minutes': 30,
      'grace_minutes': 5,
      'absent_after': '12:00',
      'working_days': weekdays.take(5).toList(),
    },
    'lateness': {
      'enabled': true,
      'max_late': 5,
      'period': 'month',
      'notify_ids': <String>[],
      'notify_line_manager': true,
    },
    'holidays': [
      for (final (date, name) in [
        ('2026-12-25', 'Christmas Day'),
        ('2026-12-26', 'Boxing Day'),
        ('2027-01-01', "New Year's Day"),
      ])
        {
          'id': 'hol-$date',
          'date': date,
          'name': name,
          'source': 'public',
          'observed': true,
        },
    ],
    'exempt': <Object>[],
    'country': 'NG',
    'timezone': 'Africa/Lagos',
    'can_edit': true,
  });

  @override
  Future<AttendanceSettings> save(AttendanceSettings settings) async =>
      _saved = AttendanceSettings({
        ...settings.toRequest()..remove('exempt_ids'),
        'exempt': settings.doc['exempt'] ?? <Object>[],
        'can_edit': true,
      });
}
