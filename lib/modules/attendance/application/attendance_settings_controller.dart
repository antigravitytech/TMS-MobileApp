import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/attendance_settings_repository.dart';
import '../domain/attendance_settings.dart';
import 'attendance_controller.dart';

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

int _minutes(String hm) {
  final p = hm.split(':');
  return (int.tryParse(p.first) ?? 0) * 60 +
      (int.tryParse(p.elementAtOrNull(1) ?? '') ?? 0);
}

final _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');

/// Whether [ip] is a dotted IPv4 address.
bool validIp(String ip) {
  final m = _ipv4.firstMatch(ip.trim());
  return m != null &&
      [for (var i = 1; i <= 4; i++) int.parse(m[i]!)].every((n) => n <= 255);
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
