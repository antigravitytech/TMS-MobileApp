import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/admin_repository.dart';
import '../domain/admin.dart';
import 'admin_controller.dart';

final joinRequestsProvider =
    AsyncNotifierProvider.autoDispose<
      JoinRequestsController,
      List<JoinRequest>
    >(JoinRequestsController.new, retry: (_, _) => null);

/// People who asked to join with the signup link.
class JoinRequestsController extends AsyncNotifier<List<JoinRequest>> {
  @override
  Future<List<JoinRequest>> build() => guardSession(
    ref,
    () => ref.watch(adminRepositoryProvider).joinRequests(),
  );

  Future<void> answer(JoinRequest request, {required bool approve}) async {
    await guardSession(
      ref,
      () => ref
          .read(adminRepositoryProvider)
          .answerJoinRequest(request, approve: approve),
    );
    if (!ref.mounted) return;
    state = AsyncData([
      for (final r in state.value ?? const <JoinRequest>[])
        if (r.membershipId != request.membershipId) r,
    ]);
    if (approve) ref.invalidate(membersProvider);
  }
}

final signupLinkProvider =
    AsyncNotifierProvider.autoDispose<SignupLinkController, SignupLink>(
      SignupLinkController.new,
      retry: (_, _) => null,
    );

class SignupLinkController extends AsyncNotifier<SignupLink> {
  AdminRepository get _repository => ref.read(adminRepositoryProvider);

  @override
  Future<SignupLink> build() =>
      guardSession(ref, () => ref.watch(adminRepositoryProvider).signupLink());

  Future<void> setEnabled(bool enabled) =>
      _set(() => _repository.setSignupLink(enabled: enabled));

  Future<void> regenerate() => _set(_repository.regenerateSignupLink);

  Future<void> _set(Future<SignupLink> Function() write) async {
    final link = await guardSession(ref, write);
    if (ref.mounted) state = AsyncData(link);
  }
}

/// The catalog key of what's wrong with a bulk invite, or null.
String? bulkInviteError(List<MemberInvite> invites) =>
    invites.isEmpty ? 'admin.bulk.need_one' : null;

/// Invites several people, then refreshes the member list.
Future<BulkResult> sendBulkInvites(Ref ref, List<MemberInvite> invites) async {
  final result = await guardSession(
    ref,
    () => ref.read(adminRepositoryProvider).bulkInvite(invites),
  );
  ref.invalidate(membersProvider);
  return result;
}

/// Bulk invites and CSV uploads, as one-shot actions. Kept alive: screens
/// only read it, and an action keeps using its ref after the request.
final bulkInvitesProvider = Provider<BulkInvites>(BulkInvites.new);

class BulkInvites {
  BulkInvites(this._ref);
  final Ref _ref;

  Future<BulkResult> invite(List<MemberInvite> invites) =>
      sendBulkInvites(_ref, invites);

  Future<BulkResult> upload(String path, String name) async {
    final result = await guardSession(
      _ref,
      () => _ref.read(adminRepositoryProvider).uploadCsv(path, name),
    );
    _ref.invalidate(membersProvider);
    return result;
  }

  Future<Uint8List> template() => guardSession(
    _ref,
    () => _ref.read(adminRepositoryProvider).csvTemplate(),
  );
}
