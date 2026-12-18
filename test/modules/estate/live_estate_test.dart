import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/data/auth_repository.dart';
import 'package:sabi_pipu_tms/modules/estate/application/estate_space.dart';
import 'package:sabi_pipu_tms/modules/estate/data/estate_space_repository.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'estate_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late EstateTransport transport;
  final provider = estateSpaceProvider(estateWorkspace.id);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  setUp(() {
    transport = EstateTransport();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authRepositoryProvider.overrideWithValue(const EstateAuth()),
        accountWorkspacesProvider.overrideWith((_) async => [estateWorkspace]),
        networkCallsRepositoryProvider.overrideWithValue(transport),
      ],
    );
    container.read(accountSessionProvider.notifier).update(estateMember);
  });

  Future<EstateSpace> ready() async {
    container.listen(accountWorkspacesProvider, (_, _) {});
    await container.read(accountWorkspacesProvider.future);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  List<WorkspaceRecord> rows(WorkspaceSection section) => container
      .read(provider)
      .requireValue
      .snapshot
      .workspace
      .items(section)
      .toList();

  Future<List<EstateResident>> residents() async {
    final members = estateMembersProvider(estateWorkspace.id);
    container.listen(members, (_, _) {});
    return container.read(members.future);
  }

  test('lists active members for the pickers', () async {
    await ready();
    expect(await residents(), [
      (id: 'u-ada', name: 'Ada Obi', detail: 'House 5', photo: null),
      (id: 'u-tunde', name: 'Tunde Obi', detail: '', photo: null),
    ]);
  });

  test('adds a levy per resident, as the web does, and removes one', () async {
    final space = await ready();
    final people = await residents();
    await expectLater(
      space.addLevy(const [], amount: '100'),
      throwsA(EstateInputError.house),
    );
    await expectLater(
      space.addLevy(people, amount: '0'),
      throwsA(EstateInputError.amount),
    );
    await expectLater(
      space.addLevy(people, amount: '100', paid: '120'),
      throwsA(EstateInputError.paid),
    );
    expect(transport.writes, isEmpty);
    await space.addLevy(
      people,
      amount: '120.00',
      paid: '20',
      due: DateTime(2026, 12, 31),
      note: ' Q4 service charge ',
    );
    expect(transport.writes, [
      for (final (id, name) in [('u-ada', 'Ada Obi'), ('u-tunde', 'Tunde Obi')])
        {
          'module': 'levies',
          'action': 'add',
          'fields': {
            'title': name,
            'member': id,
            'amount': '120.00',
            'paid': '20.00',
            'due': '2026-12-31',
            'note': 'Q4 service charge',
          },
        },
    ]);
    final levies = rows(WorkspaceSection.levies);
    expect(levies.map((l) => (l.title, l.paid, l.notes)), [
      ('Ada Obi', 2000, 'Q4 service charge'),
      ('Tunde Obi', 2000, 'Q4 service charge'),
    ]);
    expect(levies.first.date, DateTime(2026, 12, 31));

    await space.removeLevy(levies.last);
    expect(transport.writes.last, {
      'module': 'levies',
      'action': 'remove',
      'item': levies.last.id,
    });
    expect(rows(WorkspaceSection.levies), hasLength(1));
  });

  test('refuses a payment against a changed balance', () async {
    final space = await ready();
    await space.addLevy((await residents()).take(1).toList(), amount: '120.00');
    final quote = rows(WorkspaceSection.levies).single;
    expect(container.read(provider).requireValue.snapshot.target, 60000);

    // Another resident records a payment first.
    transport.levies.single['paid'] = '20.00';
    await expectLater(
      space.payLevy(quote, 5000),
      throwsA(EstateInputError.changed),
    );
    expect(rows(WorkspaceSection.levies).single.paid, 2000);
    final fresh = rows(WorkspaceSection.levies).single;
    await space.payLevy(fresh, 10000);
    expect(transport.writes.last, {
      'module': 'levies',
      'action': 'pay',
      'item': fresh.id,
      'amount': '100.00',
    });
    expect(rows(WorkspaceSection.levies).single.outstanding, 0);
  });

  test('reports an issue with its assignee, due date and note, moves it '
      'through open, doing and done, and removes it', () async {
    final space = await ready();
    await expectLater(space.addIssue(' '), throwsA(EstateInputError.issue));
    await space.addIssue(
      ' Water leak by Gate 2 ',
      owner: 'u-tunde',
      due: DateTime(2026, 12, 14),
      note: ' Near the guard post ',
    );
    expect(transport.writes.last, {
      'module': 'issues',
      'action': 'add',
      'fields': {
        'title': 'Water leak by Gate 2',
        'owner': 'u-tunde',
        'due': '2026-12-14',
        'note': 'Near the guard post',
      },
    });
    final issue = rows(WorkspaceSection.issues).single;
    expect(
      (issue.person, issue.date, issue.notes),
      ('u-tunde', DateTime(2026, 12, 14), 'Near the guard post'),
    );
    await space.setIssueStage(issue, 1);
    expect(transport.writes.last['status'], 'doing');
    await space.setIssueStage(rows(WorkspaceSection.issues).single, 2);
    expect(transport.writes.last['status'], 'done');
    expect(rows(WorkspaceSection.issues).single.status, WorkspaceStatus.done);
    await space.setIssueStage(rows(WorkspaceSection.issues).single, 0);
    expect(transport.writes.last['status'], 'open');
    transport.issues.single['title'] = 'Water leak fixed by plumber';
    await expectLater(
      space.removeIssue(issue),
      throwsA(EstateInputError.changed),
    );
    await space.removeIssue(rows(WorkspaceSection.issues).single);
    expect(transport.issues, isEmpty);

    // Without an assignee or date, only the title goes.
    await space.addIssue('Broken streetlight');
    expect(transport.writes.last['fields'], {'title': 'Broken streetlight'});
  });

  test('posts and removes notices', () async {
    final space = await ready();
    await expectLater(space.postNotice(' '), throwsA(EstateInputError.notice));
    await space.postNotice(' Water off on Thursday ');
    expect(transport.notices.single['title'], 'Water off on Thursday');
    final notice = rows(WorkspaceSection.notices).single;
    await space.removeNotice(notice);
    expect(transport.writes.last, {
      'module': 'notices',
      'action': 'remove',
      'item': notice.id,
    });
    expect(transport.notices, isEmpty);
  });
}
