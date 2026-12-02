import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../admin/data/admin_repository.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../domain/visitor_setup.dart';
import 'live_visitor_setup_repository.dart';
import 'mock_visitor_setup_repository.dart';

/// Preview setup changes, kept for the app session.
final mockVisitorSetupProvider = Provider<MockVisitorSetupStore>(
  (_) => MockVisitorSetupStore(),
);

final visitorSetupRepositoryProvider = Provider<VisitorSetupRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveVisitorSetupRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  final space = ref.watch(localWorkspacesProvider).value?.active;
  return MockVisitorSetupRepository(
    ref.watch(mockVisitorSetupProvider),
    scope: space?.id ?? 'business',
    name: space?.name ?? 'Acme Group',
    people: () async => ref.read(adminRepositoryProvider).people(),
  );
});

/// Setting up how guests arrive: desks, the self check-in code, the guest
/// page, who can see guests, and the record of admin actions. Owners and
/// admins use these.
abstract class VisitorSetupRepository {
  Future<List<DeskSetup>> desks();
  Future<void> saveDesk(DeskSetup desk);
  Future<void> deleteDesk(DeskSetup desk);

  Future<CheckinSettings> settings();
  Future<CheckinSettings> saveSettings(CheckinSettings settings);

  /// Active codes first, then replaced ones.
  Future<List<EntryPoint>> entryPoints();

  /// Replaces a code; the printed one stops working.
  Future<void> regenerate(EntryPoint entry);

  Future<List<GuestAccess>> access();
  Future<void> setAccess(GuestAccess person, GuestRole role);

  Future<List<GuestAuditEntry>> auditLog({String? action});
}
