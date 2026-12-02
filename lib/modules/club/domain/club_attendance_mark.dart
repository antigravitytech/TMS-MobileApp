import '../../workspace/domain/workspace_kind.dart';

enum ClubAttendanceMark {
  present('yes', WorkspaceStatus.confirmed),
  maybe('maybe', WorkspaceStatus.maybe),
  absent('no', WorkspaceStatus.declined);

  const ClubAttendanceMark(this.apiValue, this.status);

  final String apiValue;
  final WorkspaceStatus status;

  static ClubAttendanceMark? fromStatus(WorkspaceStatus status) =>
      values.where((mark) => mark.status == status).firstOrNull;
}
