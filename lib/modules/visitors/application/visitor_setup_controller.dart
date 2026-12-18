import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/guest_visits_repository.dart';
import '../data/visitor_setup_repository.dart';
import '../domain/guest_visit.dart';
import '../domain/visitor_setup.dart';
import 'visitors_controller.dart';

/// The catalog key of what's wrong with [desk], or null. The server checks
/// the same: a 2–60 character name, a 2–4 letter code and a receiver.
String? deskSetupError(DeskSetup desk) {
  final name = desk.name.trim();
  if (name.length < 2 || name.length > 60) {
    return 'visitors.setup.desk_name_error';
  }
  if (!RegExp(r'^[A-Za-z]{2,4}$').hasMatch(desk.code.trim())) {
    return 'visitors.setup.desk_code_error';
  }
  if (desk.receivers.isEmpty) return 'visitors.setup.desk_receiver_error';
  return null;
}

/// The catalog key of what's wrong with [s], or null.
String? checkinSettingsError(CheckinSettings s) {
  final url = s.privacyUrl.trim();
  if (url.isNotEmpty &&
      !(Uri.tryParse(url)?.isAbsolute == true && url.startsWith('http'))) {
    return 'visitors.setup.privacy_error';
  }
  if (s.reasons.isEmpty) return 'visitors.setup.reasons_error';
  if (s.hostScope == HostScope.custom && s.hostIds.isEmpty) {
    return 'visitors.checkin.hosts_error';
  }
  if ([s.perPhone, s.perOrg, s.codeAttempts, s.flagUnder].any((n) => n < 1)) {
    return 'visitors.checkin.limit_error';
  }
  return null;
}

final deskSetupProvider =
    AsyncNotifierProvider.autoDispose<DeskSetupController, List<DeskSetup>>(
      DeskSetupController.new,
      retry: (_, _) => null,
    );

class DeskSetupController extends AsyncNotifier<List<DeskSetup>> {
  VisitorSetupRepository get _repository =>
      ref.read(visitorSetupRepositoryProvider);

  @override
  Future<List<DeskSetup>> build() => guardSession(
    ref,
    () => ref.watch(visitorSetupRepositoryProvider).desks(),
  );

  /// Saves and reloads, since saving one desk can move the default.
  Future<void> save(DeskSetup desk) => _write(() => _repository.saveDesk(desk));
  Future<void> delete(DeskSetup desk) =>
      _write(() => _repository.deleteDesk(desk));

  Future<void> _write(Future<void> Function() write) async {
    await guardSession(ref, write);
    final desks = await guardSession(ref, _repository.desks);
    if (ref.mounted) state = AsyncData(desks);
    ref.invalidate(visitorDesksProvider);
  }
}

final checkinSettingsProvider =
    AsyncNotifierProvider.autoDispose<
      CheckinSettingsController,
      CheckinSettings
    >(CheckinSettingsController.new, retry: (_, _) => null);

class CheckinSettingsController extends AsyncNotifier<CheckinSettings> {
  @override
  Future<CheckinSettings> build() => guardSession(
    ref,
    () => ref.watch(visitorSetupRepositoryProvider).settings(),
  );

  Future<void> save(CheckinSettings settings) async {
    final saved = await guardSession(
      ref,
      () => ref.read(visitorSetupRepositoryProvider).saveSettings(settings),
    );
    if (ref.mounted) state = AsyncData(saved);
    // Turning check-in on creates the organisation's code.
    ref.invalidate(entryPointsProvider);
    ref.invalidate(guestAuditProvider);
  }
}

final entryPointsProvider =
    AsyncNotifierProvider.autoDispose<EntryPointsController, List<EntryPoint>>(
      EntryPointsController.new,
      retry: (_, _) => null,
    );

class EntryPointsController extends AsyncNotifier<List<EntryPoint>> {
  @override
  Future<List<EntryPoint>> build() => guardSession(
    ref,
    () => ref.watch(visitorSetupRepositoryProvider).entryPoints(),
  );

  /// A QR image or printable poster for [entry], as bytes to save.
  Future<Uint8List> asset(EntryPoint entry, EntryAsset asset) => guardSession(
    ref,
    () => ref.read(guestVisitsRepositoryProvider).asset(entry, asset),
  );

  /// Replaces [entry]'s code; the printed one stops working.
  Future<void> regenerate(EntryPoint entry) async {
    final repository = ref.read(visitorSetupRepositoryProvider);
    await guardSession(ref, () => repository.regenerate(entry));
    final entries = await guardSession(ref, repository.entryPoints);
    if (ref.mounted) state = AsyncData(entries);
    ref.invalidate(guestAuditProvider);
  }
}

final guestAccessProvider =
    AsyncNotifierProvider.autoDispose<GuestAccessController, List<GuestAccess>>(
      GuestAccessController.new,
      retry: (_, _) => null,
    );

class GuestAccessController extends AsyncNotifier<List<GuestAccess>> {
  @override
  Future<List<GuestAccess>> build() => guardSession(
    ref,
    () => ref.watch(visitorSetupRepositoryProvider).access(),
  );

  Future<void> set(GuestAccess person, GuestRole role) async {
    await guardSession(
      ref,
      () => ref.read(visitorSetupRepositoryProvider).setAccess(person, role),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final p in state.value ?? const <GuestAccess>[])
        p.id == person.id
            ? (
                id: p.id,
                name: p.name,
                email: p.email,
                role: role,
                photo: p.photo,
              )
            : p,
    ]);
  }
}

/// The audit log, filtered by one action when given.
final guestAuditProvider = FutureProvider.autoDispose
    .family<List<GuestAuditEntry>, String?>(
      (ref, action) => guardSession(
        ref,
        () =>
            ref.watch(visitorSetupRepositoryProvider).auditLog(action: action),
      ),
      retry: (_, _) => null,
    );
