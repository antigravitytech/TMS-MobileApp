import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../tasks/data/tasks_repository.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/meetings_repository.dart';

/// Me and the people I can book meetings with in the open workspace.
final calendarPeopleProvider = FutureProvider.autoDispose<CalendarPeople>((
  ref,
) async {
  if (ref.watch(environmentProvider).isLive) {
    final account = ref.watch(accountSessionProvider);
    final workspace = ref.watch(activeLiveWorkspaceProvider);
    final me = '${account?.firstName ?? ''} ${account?.lastName ?? ''}'.trim();
    final options = await ref
        .watch(tasksRepositoryProvider)
        .options(include: const {TaskOption.people});
    final ids = <String, String>{
      for (final p in options.people)
        if (p.id != account?.id)
          (options.people.where((other) => other.name == p.name).length > 1
                  ? '${p.name} (${p.id})'
                  : p.name):
              p.id,
    };
    final photos = {for (final p in options.people) p.id: ?p.photo};
    return (
      ids: ids,
      scope: workspace?.id ?? '',
      me: me,
      people: ids.keys.toList(),
      photos: {
        for (final MapEntry(key: label, value: id) in ids.entries)
          label: ?photos[id],
      },
    );
  }
  final preview = ref.watch(workspacePreviewProvider);
  final space = await ref.watch(
    localWorkspacesProvider.selectAsync((d) => d.active),
  );
  final previewName = '${preview.firstName} ${preview.lastName}';
  if (space == null || space.kind == WorkspaceKind.business) {
    final options = await ref
        .watch(tasksRepositoryProvider)
        .options(include: const {TaskOption.people});
    return (
      ids: const <String, String>{},
      scope: space?.id ?? 'business',
      me: previewName,
      people: [for (final p in options.people) p.name],
      photos: const <String, String>{},
    );
  }
  final me = _localMe(space) ?? previewName;
  final people = _localPeople(space).where((p) => p != me).toList();
  return (
    ids: const <String, String>{},
    scope: space.id,
    me: me,
    people: people,
    photos: const <String, String>{},
  );
});

/// The head of the house is the family preview's signed-in person.
String? _localMe(LocalWorkspace space) => space.kind == WorkspaceKind.family
    ? space
          .items(WorkspaceSection.household)
          .where((m) => m.fields['householdRole'] == 'head')
          .firstOrNull
          ?.title
    : null;

/// Household members, contacts and everyone named on a record.
List<String> _localPeople(LocalWorkspace space) {
  const directories = {
    WorkspaceSection.household,
    WorkspaceSection.clients,
    WorkspaceSection.directory,
    WorkspaceSection.congregation,
    WorkspaceSection.attendance,
  };
  final names = <String>{
    for (final r in space.records)
      if (directories.contains(r.section)) r.title.trim(),
    for (final r in space.records)
      if (r.person.trim().isNotEmpty && !r.person.contains(','))
        r.person.trim(),
  }..removeWhere((n) => n.isEmpty);
  return names.take(16).toList();
}
