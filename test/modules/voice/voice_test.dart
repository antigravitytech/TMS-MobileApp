import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/voice/application/voice_command_controller.dart';
import 'package:sabi_pipu_tms/modules/voice/application/voice_handoff.dart';
import 'package:sabi_pipu_tms/modules/voice/application/voice_prefill.dart';
import 'package:sabi_pipu_tms/modules/voice/data/voice_repository.dart';
import 'package:sabi_pipu_tms/modules/voice/domain/voice_catalog.dart';
import 'package:sabi_pipu_tms/modules/voice/domain/voice_command.dart';
import 'package:sabi_pipu_tms/modules/voice/domain/voice_match.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/active_workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';

final catalog = VoiceCatalog.fromJson(
  jsonDecode(File(voiceCatalogAsset).readAsStringSync())
      as Map<String, dynamic>,
);

VoiceCommand answer(Map<String, dynamic> json) =>
    VoiceCommand.fromJson({'matched': true, ...json});

class _Transport implements NetworkCallsRepository {
  _Transport(this.reply);
  final Object reply;
  final posts = <(String, Object?)>[];

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    posts.add((path, data));
    return ApiResponse<T>.success(reply as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository implements VoiceRepository {
  _Repository(this.reply);
  final Future<VoiceCommand> Function() reply;
  @override
  Future<VoiceCommand> resolve(VoiceRequest request) => reply();
}

ProviderContainer _container(VoiceRepository repository) =>
    ProviderContainer.test(
      overrides: [
        voiceRepositoryProvider.overrideWithValue(repository),
        voiceCatalogProvider.overrideWith((_) async => catalog),
        activeWorkspaceKindProvider.overrideWithValue(WorkspaceKind.business),
      ],
    );

void main() {
  test('every catalog destination opens a route the app has', () {
    final routes = TmsRoute.values.asNameMap();
    final sections = WorkspaceSection.values.asNameMap();
    expect(catalog.destinations, hasLength(91));
    for (final place in catalog.destinations.values) {
      expect(routes, contains(place.route), reason: place.key);
      if (place.query['section'] case final section?) {
        expect(sections, contains(section), reason: place.key);
      }
    }
    expect(catalog.globalActions.keys, containsAll(['go_back', 'sign_out']));
  });

  test('answers are checked against the catalog', () {
    expect(catalog.check(answer({'destination': 'nowhere'})).matched, isFalse);
    expect(
      catalog
          .check(answer({'destination': 'section.invoices'}), kind: 'business')
          .matched,
      isFalse,
    );
    final tasks = catalog.check(
      answer({
        'destination': 'tasks',
        'action': 'explode',
        'params': {'scope': 'mine', 'status': 'lost', 'colour': 'red'},
      }),
      kind: 'business',
    );
    expect(tasks.matched, isTrue);
    expect(tasks.action, isNull);
    expect(tasks.params, {'scope': 'mine'});

    final task = catalog.check(
      answer({
        'destination': 'new_task',
        'action': 'prefill',
        'params': {
          'title': ' Sales report ',
          'due': '2026-12-11',
          'priority': 'urgent',
        },
      }),
    );
    expect(task.action, 'prefill');
    expect(task.params, {'title': 'Sales report', 'due': '2026-12-11'});

    // send_message needs its text; without it the chat only opens.
    final message = catalog.check(
      answer({
        'destination': 'conversation',
        'action': 'send_message',
        'params': {'conversation': 'Tunde'},
      }),
    );
    expect(message.action, isNull);
    expect(message.params, {'conversation': 'Tunde'});

    final back = catalog.check(answer({'action': 'go_back'}));
    expect((back.matched, back.action), (true, 'go_back'));
    expect(catalog.check(answer({'action': 'pay_everyone'})).matched, isFalse);

    final miss = catalog.check(
      VoiceCommand.fromJson({
        'destination': null,
        'matched': false,
        'clarify': 'Which project do you want to open?',
      }),
    );
    expect(miss.message, 'Which project do you want to open?');
  });

  test(
    'live requests go to resolve-destination with the device time',
    () async {
      final transport = _Transport({
        'destination': 'new_task',
        'action': 'prefill',
        'params': {'title': 'Sales report', 'assignee': 'Tunde'},
        'confidence': 1.4,
        'clarify': null,
        'reply': 'Here is the task for Tunde.',
        'matched': true,
      });
      final c = ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(
            const AppEnvironment(source: DataSource.live),
          ),
          networkCallsRepositoryProvider.overrideWithValue(transport),
          activeLiveWorkspaceProvider.overrideWithValue(
            AccountWorkspace.fromJson({
              'id': 'ws 1',
              'name': 'Acme',
              'kind': 'business',
              'approval_status': 'approved',
            }),
          ),
        ],
      );
      final command = await c
          .read(voiceRepositoryProvider)
          .resolve(
            VoiceRequest(
              transcript: '  assign Tunde the sales report ',
              locale: 'en',
              now: DateTime(2026, 12, 10, 9),
            ),
          );
      final (path, body) = transport.posts.single;
      expect(path, '/voice/resolve-destination/ws%201/');
      expect(body, {
        'transcript': 'assign Tunde the sales report',
        'locale': 'en',
        'now': VoiceRequest.localIso(DateTime(2026, 12, 10, 9)),
      });
      expect(
        VoiceRequest.localIso(DateTime(2026, 12, 10, 9)),
        matches(RegExp(r'^2026-12-10T09:00:00[+-]\d{2}:\d{2}$')),
      );
      expect(command.destination, 'new_task');
      expect(command.confidence, 1);
      expect(command.text('assignee'), 'Tunde');
    },
  );

  test('the preview matches what was said against the catalog', () async {
    final mock = MockVoiceRepository(() async => catalog, kind: 'business');
    Future<VoiceCommand> say(String words) => mock.resolve(
      VoiceRequest(transcript: words, locale: 'en', now: DateTime(2026)),
    );

    expect((await say('open my approvals')).destination, 'approvals');
    final search = await say('Search for the budget file.');
    expect(
      (search.destination, search.text('query')),
      ('search', 'the budget file'),
    );
    expect((await say('sign me out')).action, 'sign_out');
    expect((await say('go back')).action, 'go_back');
    final theme = await say('switch to dark mode');
    expect((theme.destination, theme.params['theme']), ('settings', 'dark'));
    expect((await say('zebra quartz')).matched, isFalse);
    // Individual pages aren't offered in a Business workspace.
    expect(
      (await say('open my invoices')).destination,
      isNot('section.invoices'),
    );
  });

  test('spoken names match the closest item', () {
    final names = ['Logo refresh', 'Sales report Q4', 'Tunde Bakare'];
    String? match(String spoken) => bestVoiceMatch(spoken, names, (n) => n);
    expect(match('the logo task'), 'Logo refresh');
    expect(match('sales report'), 'Sales report Q4');
    expect(match('Tunde'), 'Tunde Bakare');
    expect(match('budget'), isNull);
    expect(voiceSearchTerm('the logo task'), 'logo');
  });

  test('a new task is filled from what was said', () {
    const options = TaskOptions(
      me: TaskPerson('u0', 'Ada Obi'),
      people: [TaskPerson('u1', 'Tunde Bakare'), TaskPerson('u2', 'Ngozi Eze')],
      projects: [('p1', 'Website relaunch')],
    );
    final fill = voiceTaskPrefill((
      route: TmsRoute.newTask.name,
      action: 'prefill',
      params: {
        'title': 'Sales report',
        'assignee': 'Tunde',
        'due': '2026-12-11',
        'priority': 'high',
        'project': 'the website',
      },
      at: DateTime.now(),
    ), options);
    expect(fill.title, 'Sales report');
    expect(fill.assignee?.id, 'u1');
    expect(fill.due, DateTime(2026, 12, 11));
    expect(fill.priority, TaskPriority.high);
    expect(
      (fill.type, fill.place),
      (TaskType.project, ('p1', 'Website relaunch')),
    );

    final mine = voiceTaskPrefill((
      route: TmsRoute.newTask.name,
      action: null,
      params: {'assignee': 'me', 'type': 'team'},
      at: DateTime.now(),
    ), options);
    expect(mine.assignee?.id, 'u0');
    // A team task nobody named a team for stays standalone.
    expect((mine.type, mine.place), (null, null));
  });

  test('a page takes its handoff once', () async {
    final c = ProviderContainer.test();
    final handoffs = c.read(voiceHandoffProvider.notifier);
    handoffs.hand(
      'journal',
      action: 'new_note',
      params: {'text': 'Call the bank'},
    );
    expect(handoffs.take('tasks'), isNull);
    expect(handoffs.take('journal')?.params['text'], 'Call the bank');
    await Future<void>.delayed(Duration.zero);
    expect(handoffs.take('journal'), isNull);
  });

  test('the sheet keeps clarify, failures and checked answers', () async {
    var reply = () async => VoiceCommand.fromJson({
      'destination': null,
      'matched': false,
      'clarify': 'Which project?',
    });
    final c = _container(_Repository(() => reply()));
    final sub = c.listen(voiceCommandProvider, (_, _) {});
    addTearDown(sub.close);
    final voice = c.read(voiceCommandProvider.notifier);

    await voice.submit('open the project', locale: 'en');
    expect(c.read(voiceCommandProvider).phase, VoicePhase.unmatched);
    expect(c.read(voiceCommandProvider).command?.message, 'Which project?');

    // A destination the workspace doesn't have is no match.
    reply = () async => answer({'destination': 'section.gigs'});
    await voice.submit('open my gigs', locale: 'en');
    expect(c.read(voiceCommandProvider).phase, VoicePhase.unmatched);

    reply = () async =>
        throw const AccountFailure(NetworkFailureType.connection);
    await voice.submit('open my approvals', locale: 'en');
    expect(c.read(voiceCommandProvider).phase, VoicePhase.failed);

    reply = () async =>
        answer({'destination': 'approvals', 'reply': 'Approvals.'});
    await voice.submit('open my approvals', locale: 'en');
    final state = c.read(voiceCommandProvider);
    expect(
      (state.phase, state.command?.destination),
      (VoicePhase.done, 'approvals'),
    );

    voice.listenAgain();
    expect(c.read(voiceCommandProvider).phase, VoicePhase.listening);
  });
}
