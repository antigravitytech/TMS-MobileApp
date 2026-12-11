import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../data/church_notices_repository.dart';
import 'church_services.dart' show ChurchInputError;

final churchNoticesProvider = AsyncNotifierProvider.autoDispose
    .family<ChurchNotices, List<WorkspaceRecord>, String>(
      ChurchNotices.new,
      retry: (_, _) => null,
    );

/// Live church notices, newest first: post to everyone and remove.
class ChurchNotices extends AsyncNotifier<List<WorkspaceRecord>> {
  ChurchNotices(this.workspaceId);
  final String workspaceId;
  bool _saving = false;

  /// Whether a post or removal is on its way.
  bool get saving => _saving;

  @override
  Future<List<WorkspaceRecord>> build() {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(churchNoticesRepositoryProvider);
    return guardSession(ref, () => repo.load(workspaceId));
  }

  /// Posts [input] to everyone. Notices need at least two characters, as
  /// on the web.
  Future<void> post(String input) async {
    final text = input.trim();
    if (text.length < 2) throw ChurchInputError.text;
    await _write((repo) => repo.post(workspaceId, text));
  }

  Future<void> remove(WorkspaceRecord notice) =>
      _write((repo) => repo.remove(workspaceId, notice.id));

  Future<void> _write(
    Future<List<WorkspaceRecord>> Function(ChurchNoticesRepository) action,
  ) async {
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null || active.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    if (_saving) throw const AccountFailure(NetworkFailureType.conflict);
    _saving = true;
    final keepAlive = ref.keepAlive();
    try {
      final repo = ref.read(churchNoticesRepositoryProvider);
      final notices = await guardSession(ref, () => action(repo));
      if (ref.mounted) {
        state = AsyncData(notices);
        ref.invalidate(liveHomeProvider(active));
      }
    } finally {
      _saving = false;
      keepAlive.close();
    }
  }
}
