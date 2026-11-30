import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/guest_visits_repository.dart';
import '../domain/guest_visit.dart';
import 'visitor_setup_controller.dart';

/// Today's log: the default filter.
VisitFilter todayVisits() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return (status: null, reason: null, search: '', from: today, to: today);
}

final visitCapabilitiesProvider = FutureProvider.autoDispose<VisitCapabilities>(
  (ref) => guardSession(
    ref,
    () => ref.watch(guestVisitsRepositoryProvider).capabilities(),
  ),
  retry: (_, _) => null,
);

final visitLogProvider = AsyncNotifierProvider.autoDispose
    .family<VisitLogController, List<GuestVisit>, VisitFilter>(
      VisitLogController.new,
      retry: (_, _) => null,
    );

/// The visitor log for one filter, with the admin actions on a visit.
class VisitLogController extends AsyncNotifier<List<GuestVisit>> {
  VisitLogController(this.filter);
  final VisitFilter filter;

  GuestVisitsRepository get _repository =>
      ref.read(guestVisitsRepositoryProvider);

  @override
  Future<List<GuestVisit>> build() => guardSession(
    ref,
    () => ref.watch(guestVisitsRepositoryProvider).visits(filter),
  );

  Future<void> _replace(Future<GuestVisit> Function() write) async {
    final updated = await guardSession(ref, write);
    if (ref.mounted) {
      state = AsyncData([
        for (final v in state.value ?? const <GuestVisit>[])
          v.id == updated.id ? updated : v,
      ]);
    }
    ref.invalidate(inBuildingProvider);
    ref.invalidate(guestAuditProvider);
  }

  Future<void> checkOut(GuestVisit v, String note) =>
      _replace(() => _repository.checkOut(v, note: note));
  Future<void> flag(GuestVisit v, bool flagged, String note) =>
      _replace(() => _repository.flag(v, flagged, note: note));
  Future<void> voidVisit(GuestVisit v, String note) =>
      _replace(() => _repository.voidVisit(v, note: note));

  Future<void> delete(GuestVisit v) async {
    await guardSession(ref, () => _repository.delete(v));
    if (ref.mounted) {
      state = AsyncData([
        for (final x in state.value ?? const <GuestVisit>[])
          if (x.id != v.id) x,
      ]);
    }
    ref.invalidate(inBuildingProvider);
    ref.invalidate(guestAuditProvider);
  }

  Future<Uint8List> export(ExportFormat format) async {
    final bytes = await guardSession(
      ref,
      () => _repository.export(filter, format),
    );
    ref.invalidate(guestAuditProvider);
    return bytes;
  }
}

/// Who is inside now, refreshed every 15 seconds while shown.
final inBuildingProvider =
    AsyncNotifierProvider.autoDispose<InBuildingController, InBuilding>(
      InBuildingController.new,
      retry: (_, _) => null,
    );

class InBuildingController extends AsyncNotifier<InBuilding> {
  @override
  Future<InBuilding> build() {
    final repository = ref.watch(guestVisitsRepositoryProvider);
    final timer = Timer.periodic(const Duration(seconds: 15), (_) async {
      try {
        final fresh = await repository.inBuilding();
        if (ref.mounted) state = AsyncData(fresh);
      } catch (_) {
        // The next refresh tries again.
      }
    });
    ref.onDispose(timer.cancel);
    return guardSession(ref, repository.inBuilding);
  }

  /// Checks a guest out from the roll call.
  Future<void> checkOut(GuestVisit v) async {
    final repository = ref.read(guestVisitsRepositoryProvider);
    await guardSession(ref, () => repository.checkOut(v));
    final fresh = await guardSession(ref, repository.inBuilding);
    if (ref.mounted) state = AsyncData(fresh);
    ref.invalidate(visitLogProvider);
  }
}

/// The catalog key of what's wrong with a location name, or null.
String? locationError(String name) =>
    name.trim().length < 2 ? 'visitors.checkin.location_name_error' : null;

final guestLocationsProvider =
    AsyncNotifierProvider.autoDispose<
      GuestLocationsController,
      List<GuestLocation>
    >(GuestLocationsController.new, retry: (_, _) => null);

/// Branches and entrances; each one gets its own printed code.
class GuestLocationsController extends AsyncNotifier<List<GuestLocation>> {
  GuestVisitsRepository get _repository =>
      ref.read(guestVisitsRepositoryProvider);

  @override
  Future<List<GuestLocation>> build() => guardSession(
    ref,
    () => ref.watch(guestVisitsRepositoryProvider).locations(),
  );

  Future<void> save({String? id, required String name, String address = ''}) =>
      _write(
        () => _repository.saveLocation(
          id: id,
          name: name.trim(),
          address: address.trim(),
        ),
      );

  Future<void> delete(GuestLocation location) =>
      _write(() => _repository.deleteLocation(location));

  Future<void> _write(Future<void> Function() write) async {
    await guardSession(ref, write);
    final fresh = await guardSession(ref, _repository.locations);
    if (ref.mounted) state = AsyncData(fresh);
    // Locations add and remove printed codes.
    ref.invalidate(entryPointsProvider);
    ref.invalidate(guestAuditProvider);
  }
}
