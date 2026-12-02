import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/location_service.dart';

import '../../authentication/application/account_session.dart';
import '../data/attendance_settings_repository.dart';
import '../domain/attendance_settings.dart';
import 'attendance_controller.dart';

/// The tab Attendance opens on: 0 for Today, 3 for Settings. Workspace
/// settings sets it before opening Attendance; the screen reads it once
/// and resets it.
final attendanceStartTabProvider = NotifierProvider<AttendanceStartTab, int>(
  AttendanceStartTab.new,
);

class AttendanceStartTab extends Notifier<int> {
  @override
  int build() => 0;

  void settings() => state = 3;

  void reset() => state = 0;
}

/// The workspace's clock-in rules, for the Settings tab.
final attendanceSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      AttendanceSettingsController,
      AttendanceSettings
    >(AttendanceSettingsController.new, retry: (_, _) => null);

class AttendanceSettingsController extends AsyncNotifier<AttendanceSettings> {
  @override
  Future<AttendanceSettings> build() => guardSession(
    ref,
    () => ref.watch(attendanceSettingsRepositoryProvider).load(),
  );

  /// Saves [settings] and takes the server's copy. Today and the month are
  /// refreshed, since their windows and holidays come from these rules.
  Future<void> save(AttendanceSettings settings) async {
    final saved = await guardSession(
      ref,
      () => ref.read(attendanceSettingsRepositoryProvider).save(settings),
    );
    if (!ref.mounted) return;
    state = AsyncData(saved);
    ref
      ..invalidate(attendanceTodayProvider)
      ..invalidate(attendanceMonthProvider);
  }
}

/// Where the device is now, to save as an office location; null when
/// location is off, refused or slow.
Future<DevicePosition?> currentOfficePosition(WidgetRef ref) =>
    ref.read(locationServiceProvider).current();

int _minutes(String hm) {
  final p = hm.split(':');
  return (int.tryParse(p.first) ?? 0) * 60 +
      (int.tryParse(p.elementAtOrNull(1) ?? '') ?? 0);
}

final _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');
final _ipv6 = RegExp(r'^[0-9a-fA-F:]+$');

/// Whether [entry] is an IPv4 or IPv6 address, or a CIDR range of one,
/// as the server accepts.
bool validIp(String entry) {
  final parts = entry.trim().split('/');
  if (parts.length > 2) return false;
  final ip = parts.first;
  final v4 = _ipv4.firstMatch(ip);
  final v6 = v4 == null && ip.contains(':') && _ipv6.hasMatch(ip);
  if (v4 == null && !v6) return false;
  if (v4 != null &&
      ![
        for (var i = 1; i <= 4; i++) int.parse(v4[i]!),
      ].every((n) => n <= 255)) {
    return false;
  }
  if (parts.length == 1) return true;
  final bits = int.tryParse(parts[1]);
  return bits != null && bits >= 0 && bits <= (v6 ? 128 : 32);
}

/// The catalog key of what's wrong with [s], or null. Mirrors the server's
/// 422 checks so most mistakes are caught before saving.
String? attendanceSettingsError(AttendanceSettings s) {
  if (s.days.isEmpty) return 'attendance.settings.need_day';
  if (_minutes(s.end) <= _minutes(s.start)) {
    return 'attendance.settings.end_before_start';
  }
  if (s.flexible &&
      (_minutes(s.startUntil) < _minutes(s.start) ||
          _minutes(s.endUntil) < _minutes(s.end))) {
    return 'attendance.settings.window_order';
  }
  if (_minutes(s.absentAfter) <= _minutes(s.start)) {
    return 'attendance.settings.absent_order';
  }
  if (s.graceMinutes < 0 || s.graceMinutes > 120) {
    return 'attendance.settings.bad_grace';
  }
  if (s.enabled && s.geofence && s.locations.isEmpty) {
    return 'attendance.settings.need_location';
  }
  if (s.enabled && s.wifi && s.networks.isEmpty) {
    return 'attendance.settings.need_network';
  }
  return null;
}
