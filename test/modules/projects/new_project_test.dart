import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/services/shared_pref_service.dart';
import 'package:sabi_pipu_tms/modules/projects/application/new_project_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'project_fixtures.dart';

const _create = 'POST /project/create-project/ws/';
const _save = 'PUT /project/update-plan/new/';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNetwork network;
  late ProviderContainer c;
  late Map<String, Map<String, dynamic>> drafts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
    drafts = {};
    network = FakeNetwork({
      _create: (_) => {'id': 'new', 'name': 'Launch'},
      _save: (s) => {
        ...(s.data! as Map<String, dynamic>)['plan'] as Map<String, dynamic>,
        'version': ((s.data! as Map)['base_version'] as int) + 1,
      },
      'GET /project/list-drafts/ws/': (_) => {'items': drafts.values.toList()},
    });
    c = liveContainer(network);
  });

  /// Starts the wizard and answers the calls its draft makes.
  NewProjectController start() {
    final sub = c.listen(newProjectProvider, (_, _) {});
    addTearDown(sub.close);
    final id = c.read(newProjectProvider).draft.id;
    network.answers['PUT /project/save-draft/ws/$id/'] = (s) {
      drafts[id] = jsonDecode(jsonEncode(s.data)) as Map<String, dynamic>;
      return null;
    };
    network.answers['DELETE /project/delete-draft/ws/$id/'] = (_) {
      drafts.remove(id);
      return null;
    };
    return c.read(newProjectProvider.notifier);
  }

  NewProjectState state() => c.read(newProjectProvider);
  ProjectTemplate template() => builtInTemplate('website')!;
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  NewProjectController ready() => start()
    ..change((d) => d.copyWith(name: 'Launch', outcome: 'Live'))
    ..pick(template());

  test('each step says what is missing before moving on', () {
    final w = start();
    expect(w.next(), NewProjectIssue.nameTooShort);
    w.change((d) => d.copyWith(name: 'Launch'));
    w.change(
      (d) => d.copyWith(due: () => d.start.subtract(const Duration(days: 1))),
    );
    expect(w.next(), NewProjectIssue.badDates);
    w.change((d) => d.copyWith(due: () => null));
    for (final step in [
      ProjectStep.level,
      ProjectStep.people,
      ProjectStep.work,
    ]) {
      expect(w.next(), isNull);
      expect(state().step, step);
    }
    expect(w.next(), NewProjectIssue.pickTemplate);
    w
      ..pick(template())
      ..updateDeliverable(
        state().draft.plan!.deliverables.first.key,
        (d) => d.copyWith(name: ''),
      );
    expect(w.next(), NewProjectIssue.fixPlan);
    w.goTo(ProjectStep.review);
    expect(state().step, ProjectStep.work);
  });

  test('creating saves the plan as a draft, then publishes it', () async {
    final w = ready()
      ..setTeam(['me', 'ada'])
      ..setRole('ada', 'member')
      ..invite(['zoe@x.test'], 'viewer', const {});
    await w.create('Website');
    final body = network.bodies(_create).single;
    expect(body['name'], 'Launch');
    expect(body['owner_id'], 'me');
    expect(body['members'], [
      {'user_id': 'me', 'role': 'project_manager'},
      {'user_id': 'ada', 'role': 'member'},
    ]);
    expect(body['invites'], [
      {'email': 'zoe@x.test', 'role': 'viewer'},
    ]);
    final [first, second] = network.bodies(_save);
    expect((first['base_version'], (first['plan'] as Map)['draft']), (1, true));
    expect(
      (second['base_version'], (second['plan'] as Map)['draft']),
      (2, false),
    );
    expect((second['plan'] as Map)['project_id'], 'new');
    final launched = state().launched!;
    expect(launched.project.id, 'new');
    expect((launched.people, launched.invites), (3, 1));
    expect(
      launched.tasks,
      template().deliverables.fold<int>(0, (n, d) => n + d.tasks.length),
    );
    await settle();
    expect(drafts, isEmpty);
    expect(await c.read(projectDraftsProvider.future), isEmpty);
  });

  test('a plan that cannot be published still names its project', () async {
    final w = ready();
    var saves = 0;
    final ok = network.answers[_save]!;
    network.answers[_save] = (s) =>
        saves++ == 0 ? ok(s) : const Refused(500, NetworkFailureType.server);
    await expectLater(
      w.create(''),
      throwsA(
        isA<ProjectNotPublished>().having((e) => e.project.id, 'id', 'new'),
      ),
    );
    expect(state().busy, isFalse);
    await settle();
  });

  test('a project that cannot be created keeps its draft', () async {
    final w = ready();
    network.answers[_create] = (_) =>
        const Refused(400, NetworkFailureType.validation);
    await expectLater(w.create(''), failsWith(NetworkFailureType.validation));
    expect(state().busy, isFalse);
    expect(state().launched, isNull);
    await Future<void>.delayed(NewProjectController.saveAfter * 1.2);
    expect(drafts, hasLength(1));
  });

  test('typing is kept on the device, then sent once', () async {
    final w = start();
    for (final name in ['L', 'La', 'Launch']) {
      w.change((d) => d.copyWith(name: name));
    }
    await settle();
    expect(drafts, isEmpty);
    final raw = (await SharedPreferences.getInstance()).getString(
      'project-drafts:ws:me',
    );
    expect(raw, contains('Launch'));
    await Future<void>.delayed(NewProjectController.saveAfter * 1.2);
    expect(drafts.values.single['name'], 'Launch');
    expect(
      network.sent.where((s) => s.path.contains('save-draft')),
      hasLength(1),
    );
    expect(state().saved, DraftSaved.server);
  });

  test('a draft left behind can be continued where it stopped', () async {
    ready().next();
    final id = state().draft.id;
    await Future<void>.delayed(NewProjectController.saveAfter * 1.2);
    final kept = (await c.read(projectDraftsProvider.future)).single;
    expect((kept.id, kept.name, kept.step), (id, 'Launch', 1));
    expect(kept.plan!.deliverables, hasLength(template().deliverables.length));
    c.read(continuedDraftProvider.notifier).set(kept);
    c.invalidate(newProjectProvider);
    expect(state().draft.id, id);
    expect(state().step, ProjectStep.level);
    await settle();
    expect(c.read(continuedDraftProvider), isNull);
  });

  test('without a connection the draft stays on this device', () async {
    final w = start();
    network.answers.removeWhere((k, _) => k.contains('save-draft'));
    network.answers['PUT /project/save-draft/ws/${state().draft.id}/'] = (_) =>
        const Refused(0, NetworkFailureType.connection);
    network.answers['GET /project/list-drafts/ws/'] = (_) =>
        const Refused(0, NetworkFailureType.connection);
    w.change((d) => d.copyWith(name: 'Offline'));
    await Future<void>.delayed(NewProjectController.saveAfter * 1.2);
    expect(state().saved, DraftSaved.device);
    expect((await c.read(projectDraftsProvider.future)).single.name, 'Offline');
  });

  test('a discarded draft does not come back', () async {
    final w = ready();
    await w.discard();
    await Future<void>.delayed(NewProjectController.saveAfter * 1.2);
    expect(drafts, isEmpty);
    expect(await c.read(projectDraftsProvider.future), isEmpty);
  });

  test('leaving the team also leaves the plan and the reviews', () {
    final w = ready()
      ..setTeam(['me', 'ada'])
      ..change((d) => d.copyWith(confirmers: ['ada']));
    final first = state().draft.plan!.deliverables.first;
    w.updateTask(
      first.key,
      first.tasks.first.uid,
      (t) => t.copyWith(owner: () => 'ada'),
    );
    w.removeMember('ada');
    expect(state().confirmers, ['me']);
    final doc = w.preview('')!.document;
    expect({for (final t in doc.tasks) t.owner}, {'me'});
  });
}
