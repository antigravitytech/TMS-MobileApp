import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../specials/domain/special_schedule_draft.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/club_space_repository.dart';
import '../domain/club_attendance_mark.dart';

enum ClubSessionInputError implements Exception { title, date }

enum ClubFeeInputError implements Exception { member, amount, balanceChanged }

enum ClubNoticeInputError implements Exception { text }

enum ClubAttendanceInputError implements Exception { name }

typedef ClubSpaceState = ({LocalWorkspace workspace, bool saving});

final clubSpaceProvider = AsyncNotifierProvider.autoDispose
    .family<ClubSpace, ClubSpaceState, String>(
      ClubSpace.new,
      retry: (_, _) => null,
    );

class ClubSpace extends AsyncNotifier<ClubSpaceState> {
  ClubSpace(this.workspaceId);

  final String workspaceId;

  @override
  Future<ClubSpaceState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repository = ref.watch(clubSpaceRepositoryProvider);
    final workspace = await guardSession(
      ref,
      () => repository.load(workspaceId),
    );
    return (workspace: workspace, saving: false);
  }

  Future<void> add(SpecialScheduleDraft draft) async {
    final title = draft.title.trim();
    if (title.isEmpty) throw ClubSessionInputError.title;
    if (draft.date == null) throw ClubSessionInputError.date;
    await _write(
      (repository, _) => repository.add(
        workspaceId,
        SpecialScheduleDraft(
          title: title,
          date: draft.date,
          time: draft.time,
          venue: draft.venue.trim(),
          lead: draft.lead.trim(),
          note: draft.note.trim(),
        ),
      ),
    );
  }

  Future<void> toggleHeld(String id) => _write((repository, workspace) {
    final session = _session(workspace, id);
    return repository.setHeld(
      workspaceId,
      id,
      session.status != WorkspaceStatus.done,
    );
  });

  Future<void> remove(String id) => _write((repository, workspace) {
    final session = _session(workspace, id);
    return repository.remove(workspaceId, session.id);
  });

  Future<void> addFee(String name, String amount) async {
    final member = name.trim();
    if (member.isEmpty) throw ClubFeeInputError.member;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw ClubFeeInputError.amount;
    await _write(
      (repository, _) => repository.addFee(workspaceId, member, kobo),
    );
  }

  Future<void> postNotice(String draft) async {
    final text = draft.trim();
    if (text.isEmpty) throw ClubNoticeInputError.text;
    await _write((repository, _) => repository.postNotice(workspaceId, text));
  }

  Future<void> addAttendee(String draft) async {
    final name = draft.trim();
    if (name.isEmpty) throw ClubAttendanceInputError.name;
    await _write((repository, _) => repository.addAttendee(workspaceId, name));
  }

  Future<void> markAttendance(String id, ClubAttendanceMark mark) =>
      _write((repository, workspace) {
        final attendee = workspace
            .items(WorkspaceSection.attendance)
            .where((row) => row.id == id)
            .firstOrNull;
        if (attendee == null) {
          throw const AccountFailure(NetworkFailureType.notFound);
        }
        return attendee.status == mark.status
            ? Future.value(workspace)
            : repository.markAttendance(workspaceId, attendee.id, mark);
      });

  Future<void> payFee(WorkspaceRecord quote, int amount) => _write((
    repository,
    _,
  ) async {
    final latest = await guardSession(ref, () => repository.load(workspaceId));
    if (!ref.mounted ||
        ref.read(activeLiveWorkspaceProvider)?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final fee = latest
        .items(WorkspaceSection.fees)
        .where((row) => row.id == quote.id)
        .firstOrNull;
    if (fee == null ||
        fee.paid != quote.paid ||
        fee.amount != quote.amount ||
        amount <= 0 ||
        amount > fee.outstanding) {
      throw ClubFeeInputError.balanceChanged;
    }
    return repository.payFee(workspaceId, fee.id, amount);
  }, reconcileOnFailure: true);

  WorkspaceRecord _session(LocalWorkspace workspace, String id) =>
      workspace
          .items(WorkspaceSection.sessions)
          .where((row) => row.id == id)
          .firstOrNull ??
      (throw const AccountFailure(NetworkFailureType.conflict));

  Future<void> _write(
    Future<LocalWorkspace> Function(ClubSpaceRepository, LocalWorkspace)
    action, {
    bool reconcileOnFailure = false,
  }) async {
    final current = state.asData?.value;
    final active = ref.read(activeLiveWorkspaceProvider);
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    if (active?.id != workspaceId || active?.subtype != 'club') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }

    final repository = ref.read(clubSpaceRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((workspace: current.workspace, saving: true));
    try {
      final result = await guardSession(
        ref,
        () => action(repository, current.workspace),
      );
      if (ref.mounted && ref.read(activeLiveWorkspaceProvider) == active) {
        state = AsyncData((workspace: result, saving: false));
        ref.invalidate(liveHomeProvider(active!));
      }
    } on Exception {
      if (reconcileOnFailure &&
          ref.mounted &&
          ref.read(activeLiveWorkspaceProvider) == active) {
        ref.invalidate(liveHomeProvider(active!));
        final refreshed = await AsyncValue.guard(
          () => guardSession(ref, () => repository.load(workspaceId)),
        );
        if (ref.mounted && ref.read(activeLiveWorkspaceProvider) == active) {
          state = refreshed.whenData(
            (workspace) => (workspace: workspace, saving: false),
          );
        }
      }
      rethrow;
    } finally {
      if (ref.mounted &&
          state.value?.saving == true &&
          identical(state.value?.workspace, current.workspace)) {
        state = AsyncData((workspace: current.workspace, saving: false));
      }
      keepAlive.close();
    }
  }
}
