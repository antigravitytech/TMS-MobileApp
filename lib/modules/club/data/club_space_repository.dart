import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../specials/domain/special_schedule_draft.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/club_attendance_mark.dart';
import 'live_club_space_repository.dart';

final clubSpaceRepositoryProvider = Provider<ClubSpaceRepository>(
  (ref) => LiveClubSpaceRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

abstract interface class ClubSpaceRepository {
  Future<LocalWorkspace> load(String workspaceId);
  Future<LocalWorkspace> add(String workspaceId, SpecialScheduleDraft draft);
  Future<LocalWorkspace> setHeld(
    String workspaceId,
    String sessionId,
    bool held,
  );
  Future<LocalWorkspace> remove(String workspaceId, String sessionId);
  Future<LocalWorkspace> addFee(String workspaceId, String member, int amount);
  Future<LocalWorkspace> payFee(String workspaceId, String feeId, int amount);
  Future<LocalWorkspace> postNotice(String workspaceId, String text);
  Future<LocalWorkspace> addAttendee(String workspaceId, String name);
  Future<LocalWorkspace> markAttendance(
    String workspaceId,
    String id,
    ClubAttendanceMark mark,
  );
}
