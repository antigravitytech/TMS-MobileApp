import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/authorized_download.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../domain/guest_visit.dart';
import '../domain/visitor_setup.dart';
import 'live_guest_visits_repository.dart';
import 'mock_guest_visits_repository.dart';

/// Preview visits and locations, kept for the app session.
final mockGuestVisitsProvider = Provider<MockGuestVisitsStore>(
  (_) => MockGuestVisitsStore(),
);

final guestVisitsRepositoryProvider = Provider<GuestVisitsRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveGuestVisitsRepository(
      ref.watch(networkCallsRepositoryProvider),
      ref.watch(authorizedDownloadProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockGuestVisitsRepository(
    ref.watch(mockGuestVisitsProvider),
    scope: ref.watch(localWorkspacesProvider).value?.active?.id ?? 'business',
  );
});

/// Guests who check themselves in with a printed code: the visitor log,
/// who's inside, exports and the locations that have their own code.
abstract class GuestVisitsRepository {
  Future<VisitCapabilities> capabilities();

  Future<List<GuestVisit>> visits(VisitFilter filter);
  Future<InBuilding> inBuilding();

  Future<GuestVisit> checkOut(GuestVisit visit, {String note = ''});
  Future<GuestVisit> flag(GuestVisit visit, bool flagged, {String note = ''});
  Future<GuestVisit> voidVisit(GuestVisit visit, {String note = ''});
  Future<void> delete(GuestVisit visit);

  /// The visitor log as a spreadsheet, with the same filters.
  Future<Uint8List> export(VisitFilter filter, ExportFormat format);

  Future<List<GuestLocation>> locations();
  Future<void> saveLocation({String? id, required String name, String address});
  Future<void> deleteLocation(GuestLocation location);

  /// A QR image or printable poster for [entry].
  Future<Uint8List> asset(EntryPoint entry, EntryAsset asset);
}
