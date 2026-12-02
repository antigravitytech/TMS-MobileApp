import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/services/shared_pref_service.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'individual_space.dart';

/// Logs through the shared Individual space, so the entry reaches the
/// server in live mode and the local store otherwise.
final focusTimerProvider = ChangeNotifierProvider.family<FocusTimer, String>(
  (ref, id) => FocusTimer(
    id,
    (record) => ref.read(individualSpaceProvider(id).notifier).add(record),
  ),
);

/// The focus timer. A running timer is kept on the phone by its start
/// time, so it carries on after the app closes; the server has no timer.
class FocusTimer extends ChangeNotifier {
  FocusTimer(this.id, this._save, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now {
    _restore();
  }

  final String id;
  final Future<void> Function(WorkspaceRecord) _save;
  final DateTime Function() _now;
  DateTime? _startedAt;
  String? client;

  /// Whether someone picked a client (or Admin) for this timer.
  bool chosen = false;
  bool saving = false;

  String get _key => 'individual.timer.$id';

  Duration get elapsed {
    final started = _startedAt;
    if (started == null) return Duration.zero;
    final passed = _now().difference(started);
    return passed.isNegative ? Duration.zero : passed;
  }

  bool get running => _startedAt != null && !saving;

  void _restore() {
    final raw = SharedPreferencesService.getString(key: _key);
    if (raw == null) return;
    try {
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      _startedAt = DateTime.parse(saved['started'] as String);
      client = saved['client'] as String?;
      chosen = saved['chosen'] as bool? ?? true;
    } catch (_) {
      // A damaged record is dropped rather than shown as a stray timer.
      SharedPreferencesService.remove(key: _key);
    }
  }

  Future<void> _persist() async {
    final started = _startedAt;
    if (started == null) {
      await SharedPreferencesService.remove(key: _key);
      return;
    }
    await SharedPreferencesService.setString(
      key: _key,
      value: jsonEncode({
        'started': started.toIso8601String(),
        'client': client,
        'chosen': chosen,
      }),
    );
  }

  void choose(String? next) {
    if (running || saving) return;
    client = next;
    chosen = true;
    notifyListeners();
  }

  /// Starts timing; the returned future completes once the start is saved.
  Future<void> start() {
    if (saving || running) return Future.value();
    _startedAt = _now();
    notifyListeners();
    return _persist();
  }

  /// Stops the timer and logs it, rounded to the nearest 15 minutes with a
  /// minimum of 15. On failure the timer keeps running from the same start.
  Future<bool> finish(String title, String admin) async {
    if (!running) return false;
    final minutes = (elapsed.inMilliseconds / 900000).round().clamp(1, 9999);
    saving = true;
    notifyListeners();
    try {
      await _save(
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.time,
          title: title,
          person: client ?? admin,
          duration: minutes * 15,
          date: _now(),
          flagged: client != null,
        ),
      );
      _startedAt = null;
      await _persist();
      return true;
    } catch (_) {
      return false;
    } finally {
      saving = false;
      notifyListeners();
    }
  }
}
