import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../home/application/live_home.dart';
import '../../specials/domain/special_schedule_draft.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/club_attendance_mark.dart';
import 'live_club_space_repository.dart';

final clubSpaceRepositoryProvider = Provider<ClubSpaceRepository>(
  (ref) => LiveClubSpaceRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// A member's fee, as the web's "Add member fee" dialog sends it: the
/// member (linked by user id), the fee and what is already paid in kobo,
/// an optional due date and note.
typedef ClubFeeDraft = ({
  TmsMember member,
  int amount,
  int paid,
  DateTime? due,
  String note,
});

/// Someone on the attendance list: their name, position and session.
typedef ClubAttendeeDraft = ({String name, String role, String group});

abstract interface class ClubSpaceRepository {
  Future<LocalWorkspace> load(String workspaceId);

  /// Active members, for the fee member picker.
  Future<List<TmsMember>> members(String workspaceId);
  Future<LocalWorkspace> add(String workspaceId, SpecialScheduleDraft draft);

  /// Removes a session, fee, attendee or notice.
  Future<LocalWorkspace> remove(
    String workspaceId,
    WorkspaceSection section,
    String id,
  );
  Future<LocalWorkspace> addFee(String workspaceId, ClubFeeDraft fee);
  Future<LocalWorkspace> payFee(String workspaceId, String feeId, int amount);
  Future<LocalWorkspace> postNotice(String workspaceId, String text);
  Future<LocalWorkspace> addAttendee(
    String workspaceId,
    ClubAttendeeDraft attendee,
  );
  Future<LocalWorkspace> markAttendance(
    String workspaceId,
    String id,
    ClubAttendanceMark mark,
  );
}
