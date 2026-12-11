import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/church_care.dart';
import '../domain/church_giving.dart';
import '../domain/church_service.dart';
import 'live_church_repository.dart';

/// The Church payload: services, funds, gifts and pledges, and whether I
/// can manage them.
typedef ChurchSnapshot = ({
  List<ChurchService> services,
  List<ChurchFund> funds,
  List<ChurchGift> gifts,
  List<ChurchPledge> pledges,
  List<ChurchUnit> units,

  /// Prayer requests as records; private ones only for admins and authors.
  List<WorkspaceRecord> prayers,

  /// First-timer rows, turned into records once member names are known.
  List<DashboardJson> firstTimers,
  bool canManage,
});

/// A new or edited fund; [id] is null for a new one. Amounts are in kobo.
typedef FundDraft = ({
  String? id,
  String name,
  String kind,
  int target,
  String description,
  DateTime? deadline,
});

/// A new or edited service; [id] is null for a new one.
typedef ServiceDraft = ({
  String? id,
  String title,
  DateTime date,
  String? time,
  String venue,
  String minister,
  String theme,
  String scripture,
});

final churchRepositoryProvider = Provider<ChurchRepository>(
  (ref) => LiveChurchRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// Services, rosters and attendance over `/church/get-church/` and
/// `/church/action/`. Every write returns the full payload.
abstract interface class ChurchRepository {
  Future<ChurchSnapshot> load(String workspaceId);
  Future<ChurchSnapshot> saveService(String workspaceId, ServiceDraft draft);
  Future<ChurchSnapshot> deleteService(String workspaceId, String id);
  Future<ChurchSnapshot> setRoster(
    String workspaceId,
    String id,
    List<RosterSlot> roster,
  );
  Future<ChurchSnapshot> recordAttendance(
    String workspaceId,
    String id,
    ServiceAttendance attendance,
  );

  Future<ChurchSnapshot> recordGiving(
    String workspaceId, {
    required String fundId,
    required int kobo,
    required String method,
    required DateTime date,
    String name,
    String? memberId,
    String note,
  });
  Future<ChurchSnapshot> deleteGiving(String workspaceId, String id);
  Future<ChurchSnapshot> saveFund(String workspaceId, FundDraft draft);
  Future<ChurchSnapshot> deleteFund(String workspaceId, String id);
  Future<ChurchSnapshot> addPledge(
    String workspaceId, {
    required String fundId,
    required List<String> memberIds,
    required String name,
    required int kobo,
    DateTime? due,
  });
  Future<ChurchSnapshot> payPledge(String workspaceId, String id, int kobo);

  /// Any other `/church/action/` payload (units, prayer, first-timers).
  Future<ChurchSnapshot> act(String workspaceId, Map<String, Object?> payload);

  /// Active members as (user ID, display name), for the roster.
  Future<List<({String id, String name})>> members(String workspaceId);
}
