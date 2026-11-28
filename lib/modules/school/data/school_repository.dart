import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import 'school_items.dart';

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

/// A child the diary can be filtered by and items assigned to.
typedef SchoolChild = ({String name, String? id});

/// The school diary: items, work waiting for a parent's check, the
/// children, and who heads the house.
class SchoolDiary {
  const SchoolDiary({
    required this.items,
    required this.children,
    this.checks = const [],
    this.head = '',
  });
  final List<SchoolItem> items;

  /// Done work a parent can check ("Looks good" or "Do it again").
  final List<SchoolItem> checks;
  final List<SchoolChild> children;

  /// Whose initials stand for "Everyone".
  final String head;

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

  /// Adds an item of [type] for [child] (null for the whole family).
  Future<SchoolItem> add(
    String workspaceId,
    String type,
    String title,
    SchoolChild? child,
  );
}
