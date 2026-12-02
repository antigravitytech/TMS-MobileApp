import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/bills/application/bills_controller.dart';
import 'package:sabi_pipu_tms/modules/family/application/family_space.dart';
import 'package:sabi_pipu_tms/modules/bills/application/bills_list.dart';
import 'package:sabi_pipu_tms/modules/chores/application/chores_controller.dart';
import 'package:sabi_pipu_tms/modules/rewards/application/rewards_controller.dart';
import 'package:sabi_pipu_tms/modules/shopping/application/shopping_controller.dart';
import 'package:sabi_pipu_tms/modules/shopping/application/shopping_list.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/local_workspaces.dart';
import 'package:sabi_pipu_tms/modules/family/data/family_reference.dart';
import 'package:sabi_pipu_tms/modules/workspace/data/local_workspace_store.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalWorkspaceStore(await SharedPreferences.getInstance()).save(
      WorkspaceDirectory(activeId: 'family', workspaces: [familyReference()]),
    );
    container = ProviderContainer(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('Mock network call'),
        ),
      ],
    );
    await container.read(localWorkspacesProvider.future);
  });
  tearDown(() => container.dispose());

  T keep<T>(ProviderListenable<T> p) {
    final sub = container.listen(p, (_, _) {});
    addTearDown(sub.close);
    return sub.read();
  }

  test('chores hide the ledger and finished chores earn points', () async {
    keep(choreItemsProvider('family'));
    await container.read(choresBoardProvider('family').future);
    final chores = container.read(choreItemsProvider('family'));
    expect(
      chores.map((c) => c.title),
      contains('Wash the plates after dinner'),
    );
    expect(chores.where((c) => c.fields['ledger'] == 'true'), isEmpty);
    expect(keep(familyPointsProvider(('family', 'Tobi'))), 140);
    keep(choresControllerProvider('family'));
    final plates = chores.firstWhere(
      (c) => c.points == 10 && c.person == 'Tobi',
    );
    expect(
      await container
          .read(choresControllerProvider('family').notifier)
          .toggle(plates),
      ChoreDone.earned,
    );
    await container.read(choresBoardProvider('family').future);
    expect(container.read(familyPointsProvider(('family', 'Tobi'))), 150);
  });

  test('a new chore goes to the chosen person with stepped points', () async {
    keep(choresControllerProvider('family'));
    keep(choreItemsProvider('family'));
    await container.read(choresBoardProvider('family').future);
    final c = container.read(choresControllerProvider('family').notifier);
    c.pickWho('Kwame');
    expect(container.read(choresControllerProvider('family')).draft.points, 0);
    c.pickWho('Ada');
    c.stepPoints(5);
    expect(await c.add('', 'Sweep the compound'), ChoreAdded.added);
    await container.read(choresBoardProvider('family').future);
    final first = container.read(choreItemsProvider('family')).first;
    expect(
      (first.title, first.person, first.points),
      ('Sweep the compound', 'Ada', 15),
    );
  });

  test('bills summarise the term and record a half payment', () async {
    keep(billsSummaryProvider('family'));
    await container.read(billsListProvider('family').future);
    final sum = container.read(billsSummaryProvider('family'));
    expect(sum.bills.length, 4);
    expect(sum.total, 77900000);
    expect(sum.paid, 36900000);
    keep(billsControllerProvider('family'));
    final c = container.read(billsControllerProvider('family').notifier);
    final estate = sum.bills.firstWhere((b) => b.billName.startsWith('Estate'));
    expect(estate.share(BillShare.half), 3000000);
    expect(await c.payKobo(estate, estate.share(BillShare.half)), isTrue);
    await container.read(billsListProvider('family').future);
    final after = container.read(billsSummaryProvider('family'));
    expect(after.paid, 39900000);
  });

  test('rewards rank the household and spend the child points', () async {
    keep(rewardsViewProvider('family'));
    await container.read(familySpaceProvider('family').future);
    final view = container.read(rewardsViewProvider('family'));
    expect(view.people.take(3).map((p) => p.name), ['Tobi', 'Ada', 'Bisi']);
    expect(view.people[1].points, 40);
    keep(rewardsControllerProvider('family'));
    final c = container.read(rewardsControllerProvider('family').notifier);
    expect(c.cheer('Ada'), isTrue);
    expect(c.cheer('Ada'), isFalse);
    final screen = view.rewards.firstWhere((r) => r.points == 50);
    expect(await c.give(screen, view.child), isTrue);
    await container.read(familySpaceProvider('family').future);
    expect(container.read(rewardsViewProvider('family')).childPoints, 90);
  });

  test('shopping moves items between to buy, cart and bought', () async {
    keep(shoppingItemsProvider('family'));
    final items = await container.read(shoppingListProvider('family').future);
    expect(items.where(ShoppingFilter.got.matches).map((i) => i.title), [
      'Bread',
    ]);
    keep(shoppingControllerProvider('family'));
    final c = container.read(shoppingControllerProvider('family').notifier);
    await c.toggleCart(items.first);
    expect(
      container.read(shoppingItemsProvider('family')).first.status,
      WorkspaceStatus.inProgress,
    );
    expect(await c.add('Garri'), isTrue);
    expect(
      container.read(shoppingItemsProvider('family')).first.title,
      'Garri',
    );
  });
}
