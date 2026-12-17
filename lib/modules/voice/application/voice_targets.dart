import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/kit/kit.dart';
import '../../authentication/application/account_session.dart';
import '../../chat/application/chat_directory.dart';
import '../../chat/application/chat_session.dart';
import '../../chat/data/chat_repository.dart';
import '../../projects/application/project_detail_controller.dart';
import '../../search/data/search_repository.dart';
import '../../search/domain/search.dart';
import '../../tasks/application/tasks_controller.dart';
import '../../tasks/domain/task.dart';
import '../../teams/application/teams_controller.dart';
import '../domain/voice_match.dart';

/// Finds the task, project, team or chat a voice request named, and opens
/// it in the provider its page reads. Each lookup is true when something
/// matched; the caller then opens the page.
final voiceTargetsProvider = Provider(VoiceTargets.new);

class VoiceTargets {
  VoiceTargets(this._ref);
  final Ref _ref;

  /// A task reference said aloud, such as "TK-133" or "TK 133".
  static final _reference = RegExp(
    r'\b([a-z]{2,4})[\s-]?(\d+)\b',
    caseSensitive: false,
  );

  Future<SearchResults> _search(String term) async {
    final words = voiceSearchTerm(term);
    if (words.length < 2) return const SearchResults();
    return guardSession(
      _ref,
      () => _ref.read(searchRepositoryProvider).search(words),
    );
  }

  /// Opens the task called [spoken], or with that reference.
  Future<bool> openTask(String spoken) async {
    TaskItem? task;
    if (_reference.firstMatch(spoken) case final m?) {
      final code = '${m[1]}-${m[2]}'.toUpperCase();
      final found = await _search(code);
      task = found.tasks
          .map((hit) => hit.task)
          .where((t) => t.reference.toUpperCase() == code)
          .firstOrNull;
    }
    task ??= bestVoiceMatch<TaskItem>(
      spoken,
      (await _search(spoken)).tasks.map((hit) => hit.task),
      (t) => t.title,
    );
    if (task == null) return false;
    _ref.read(openedTaskProvider.notifier).open(task);
    return true;
  }

  /// Opens the project called [spoken], on [section] when given. Only live
  /// projects have their own page.
  Future<bool> openProject(String spoken, {ProjectSection? section}) async {
    final project = bestVoiceMatch(
      spoken,
      (await _search(
        spoken,
      )).projects.map((hit) => hit.project).where((p) => p.id.isNotEmpty),
      (p) => p.name,
    );
    if (project == null) return false;
    _ref
        .read(openedProjectProvider.notifier)
        .open(project.id, project.name, section: section);
    return true;
  }

  /// Opens the team called [spoken].
  Future<bool> openTeam(String spoken) async {
    final teams = _ref.listen(teamsProvider.future, (_, _) {});
    try {
      final team = bestVoiceMatch(
        spoken,
        (await teams.read()).teams,
        (t) => t.name,
      );
      if (team == null) return false;
      _ref.read(openedTeamProvider.notifier).open(team);
      return true;
    } finally {
      teams.close();
    }
  }

  /// Opens the chat with the person or group called [spoken]: an existing
  /// conversation first, otherwise a new direct message with someone in
  /// the workspace of that name.
  Future<bool> openConversation(String spoken) async {
    final inbox = await _ref.read(chatDirectoryProvider.future);
    final row =
        bestVoiceMatch<ChatRow>(spoken, [
          ...inbox.recent,
          ...inbox.groups,
        ], (r) => r.name) ??
        await _startDirect(inbox, spoken);
    if (row == null) return false;
    _ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
    return true;
  }

  Future<ChatRow?> _startDirect(ChatDirectory inbox, String spoken) async {
    final person = bestVoiceMatch(
      spoken,
      (await _search(spoken)).people.where((p) => p.id.isNotEmpty),
      (p) => p.name,
    );
    if (person == null) return null;
    final row = await guardSession(
      _ref,
      () => _ref.read(chatRepositoryProvider).start(inbox, [
        ChatContact(
          kitPerson(person.name).$1,
          'a1',
          person.name,
          person.jobTitle,
          false,
          id: person.id,
        ),
      ], group: false),
    );
    _ref.invalidate(chatDirectoryProvider);
    return row;
  }
}
