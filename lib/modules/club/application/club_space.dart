import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../home/application/live_home.dart';
import '../../specials/domain/special_schedule_draft.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/club_space_repository.dart';
import '../domain/club_attendance_mark.dart';

enum ClubSessionInputError implements Exception { title, date }

enum ClubFeeInputError implements Exception {
  member,
  amount,
  paid,
  balanceChanged,
}

enum ClubNoticeInputError implements Exception { text }

enum ClubAttendanceInputError implements Exception { name }

typedef ClubSpaceState = ({LocalWorkspace workspace, bool saving});

/// Active members, for the fee member picker.
final clubMembersProvider = FutureProvider.autoDispose
    .family<List<TmsMember>, String>(
      (ref, workspaceId) => guardSession(
        ref,
        () => ref.read(clubSpaceRepositoryProvider).members(workspaceId),
      ),
      retry: (_, _) => null,
    );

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

  /// Removes a session, fee, attendee or notice.
  Future<void> remove(WorkspaceRecord record) =>
      _write((repository, workspace) {
        final current =
            workspace
                .items(record.section)
                .where((row) => row.id == record.id)
                .firstOrNull ??
            (throw const AccountFailure(NetworkFailureType.conflict));
        return repository.remove(workspaceId, current.section, current.id);
      });

  /// Adds the fee for each of [members], one row each, as the web does.
  /// [paid] may be blank for nothing paid yet.
  Future<void> addFee(
    List<TmsMember> members, {
    required String amount,
    String paid = '',
    DateTime? due,
    String note = '',
  }) async {
    if (members.isEmpty) throw ClubFeeInputError.member;
    final kobo = parseWorkspaceAmount(amount);
    if (kobo == null || kobo <= 0) throw ClubFeeInputError.amount;
    final already = paid.trim().isEmpty ? 0 : parseWorkspaceAmount(paid);
    if (already == null || already < 0 || already > kobo) {
      throw ClubFeeInputError.paid;
    }
    await _write((repository, _) async {
      LocalWorkspace? latest;
      for (final member in {for (final m in members) m.id: m}.values) {
        latest = await repository.addFee(workspaceId, (
          member: member,
          amount: kobo,
          paid: already,
          due: due,
          note: note.trim(),
        ));
      }
      return latest!;
    });
  }

  Future<void> postNotice(String draft) async {
    final text = draft.trim();
    if (text.isEmpty) throw ClubNoticeInputError.text;
    await _write((repository, _) => repository.postNotice(workspaceId, text));
  }

  /// Adds someone to the attendance list, with their position and the
  /// session they're down for.
  Future<void> addAttendee(
    String draft, {
    String role = '',
    String group = '',
  }) async {
    final name = draft.trim();
    if (name.isEmpty) throw ClubAttendanceInputError.name;
    await _write(
      (repository, _) => repository.addAttendee(workspaceId, (
        name: name,
        role: role.trim(),
        group: group.trim(),
      )),
    );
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
