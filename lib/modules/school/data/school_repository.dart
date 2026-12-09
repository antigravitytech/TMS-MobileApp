import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/school_draft.dart';
import 'school_items.dart';

export '../domain/school_draft.dart';

part 'live_school_repository.dart';
part 'mock_school_repository.dart';

final schoolRepositoryProvider = Provider<SchoolRepository>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    return LiveSchoolRepository(
      ref.watch(networkCallsRepositoryProvider),
      workspace: ref.watch(activeLiveWorkspaceProvider),
    );
  }
  return MockSchoolRepository(
    ref.read(localWorkspacesProvider.notifier),
    () async =>
        ref.read(localWorkspacesProvider).value ??
        await ref.read(localWorkspacesProvider.future),
  );
});

/// The school diary: items, work waiting for a parent's check, the
/// children, and who heads the house.
class SchoolDiary {
  const SchoolDiary({
    required this.items,
    required this.children,
    this.checks = const [],
    this.head = '',
    this.members = const [],
  });
  final List<SchoolItem> items;

  /// Done work a parent can check ("Looks good" or "Do it again").
  final List<SchoolItem> checks;
  final List<SchoolChild> children;

  /// Whose initials stand for "Everyone".
  final String head;

  /// Everyone in the family, for "Who checks it?".
  final List<SchoolChild> members;

  /// [item] as saved: replaced in place, or added first. It leaves the
  /// checks once it's no longer waiting for one.
  SchoolDiary withItem(SchoolItem item) {
    final listed = items.any((i) => i.id == item.id);
    final checkOnly = !listed && checks.any((i) => i.id == item.id);
    return SchoolDiary(
      items: listed
          ? [for (final i in items) i.id == item.id ? item : i]
          : checkOnly
          ? items
          : [item, ...items],
      checks: [
        for (final i in checks)
          if (i.id != item.id) i,
        // Live work joins the checks when it's done and I can check it.
        if (!item.keyed && item.awaitingCheck && item.canCheck) item,
      ],
      children: children,
      head: head,
      members: members,
    );
  }
}

abstract interface class SchoolRepository {
  Future<SchoolDiary> load(String workspaceId);

  /// Marks an item done, or reopens it.
  Future<SchoolItem> setDone(String workspaceId, SchoolItem item, bool done);

  /// "Looks good" ([approve]) or "Do it again", with an optional note.
  Future<SchoolItem> review(
    String workspaceId,
    SchoolItem item, {
    required bool approve,
    String note = '',
  });

  /// Saves a new item from the Add to school form.
  Future<SchoolItem> add(String workspaceId, SchoolDraft draft);
}
