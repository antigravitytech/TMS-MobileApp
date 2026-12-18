import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../domain/project_members.dart';
import 'new_project_controller.dart';
import 'project_members_controller.dart';

/// Everyone who can be put on the project being set up.
class NewProjectPeople {
  const NewProjectPeople(this.everyone, this.me, this.myName, {this.myPhoto});

  final List<ProjectCandidate> everyone;
  final String me, myName;

  /// My profile photo, when I'm not among [everyone].
  final String? myPhoto;

  ProjectCandidate? _find(String id) =>
      everyone.where((p) => p.id == id).firstOrNull;

  String nameOf(String id) =>
      _find(id)?.name ?? (id == me && myName.isNotEmpty ? myName : '—');
  String firstOf(String id) => nameOf(id).split(' ').first;
  String detailOf(String id) => _find(id)?.detail ?? '';
  String? photoOf(String id) => _find(id)?.photo ?? (id == me ? myPhoto : null);

  /// Ids by email, so an address already in the workspace needs no
  /// invitation.
  Map<String, String> get byEmail => {
    for (final p in everyone)
      if (p.detail.contains('@')) p.detail.toLowerCase(): p.id,
  };
}

final newProjectPeopleProvider = Provider.autoDispose<NewProjectPeople>((ref) {
  final me = ref.watch(newProjectProvider.select((s) => s.me));
  final account = ref.watch(accountSessionProvider);
  return NewProjectPeople(
    ref.watch(projectPeopleProvider).value ?? const [],
    me,
    account?.id == me
        ? '${account?.firstName ?? ''} ${account?.lastName ?? ''}'.trim()
        : me,
    myPhoto: account?.id == me ? account?.photo : null,
  );
});
