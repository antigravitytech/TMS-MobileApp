import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../l10n/network_failure_localization.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../authentication/domain/account.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/shopping_controller.dart';
import '../application/shopping_list.dart';
import '../domain/shopping_item_details.dart';
import 'widgets/shopping_add_form.dart';
import 'widgets/shopping_widgets.dart';

class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key, required this.workspace});
  final LocalWorkspace workspace;
  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  final _draft = TextEditingController();
  ShoppingItemDetails _details = const ShoppingItemDetails();
  bool _adding = false;
  final _changing = <String>{};
  String get _id => widget.workspace.id;
  ShoppingController get _actions =>
      ref.read(shoppingControllerProvider(_id).notifier);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _toast(String key, [Map<String, String>? args]) =>
      designToast(context, context.tr(key, namedArgs: args));

  Future<void> _add() async {
    final name = _draft.text.trim();
    if (name.isEmpty || _adding) return;
    final details = _details;
    setState(() => _adding = true);
    try {
      final ok = await _actions.add(name, details: details);
      if (!mounted) return;
      if (ok && _draft.text.trim() == name && identical(details, _details)) {
        _draft.clear();
        _details = const ShoppingItemDetails();
      }
      ok
          ? _toast('shopping.added', {'name': name})
          : _toast('workspaces.try_again');
    } on ShoppingInputError {
      if (mounted) _toast('shopping.invalid_quantity');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _editDetails() async {
    final details = await editShoppingItemDetails(context, _details);
    if (mounted && details != null) setState(() => _details = details);
  }

  Future<void> _bought(WorkspaceRecord item) async {
    final done = await _actions.toggleBought(item);
    if (!mounted) return;
    if (done == null) return _toast('workspaces.try_again');
    if (done) _toast('shopping.bought_toast', {'name': item.title});
  }

  Future<void> _cart(WorkspaceRecord item) async {
    if (await _actions.toggleCart(item) == null && mounted) {
      _toast('workspaces.try_again');
    }
  }

  Future<void> _itemAction(
    WorkspaceRecord item,
    ShoppingItemAction action,
  ) async {
    if (action == ShoppingItemAction.remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(dialog.tr('shopping.remove_item')),
          content: Text(
            dialog.tr(
              'shopping.remove_prompt',
              namedArgs: {'name': item.title},
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(dialog.tr('workspaces.cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(dialog.tr('workspaces.remove')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted || _changing.contains(item.id)) return;
    setState(() => _changing.add(item.id));
    try {
      switch (action) {
        case ShoppingItemAction.increment:
          await _actions.incrementQuantity(item);
        case ShoppingItemAction.remove:
          await _actions.remove(item);
          if (mounted) _toast('shopping.removed', {'name': item.title});
      }
    } on AccountFailure catch (error) {
      if (mounted) designToast(context, error.type.localizedMessage(context));
    } catch (_) {
      if (mounted) _toast('workspaces.try_again');
    } finally {
      if (mounted) setState(() => _changing.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext c) {
    final state = ref.watch(shoppingControllerProvider(_id));
    final live = ref.watch(environmentProvider).isLive;
    final provider = shoppingListProvider(_id);
    final list = ref.watch(provider);
    final items = list.value ?? const <WorkspaceRecord>[];
    final visible = items.where(state.filter.matches).toList();
    final demo = items.any((r) => r.id.startsWith('family-ref-'));
    return Scaffold(
      backgroundColor: c.background,
      bottomNavigationBar: WorkspaceNavigation(
        kind: WorkspaceKind.family,
        active: TmsRoute.home,
        badges: !live,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KitHeader(
              title: c.tr('shopping.title'),
              subtitle: c.tr('shopping.subtitle'),
              back: c.tr('shopping.back'),
              action: KitIconButton(
                icon: TmsIcons.share,
                tooltip: c.tr('shopping.share'),
                onPressed: () => _toast(
                  live ? 'shopping.share_unavailable' : 'shopping.shared',
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: ShoppingAddForm(
                controller: _draft,
                details: _details,
                onDetails: _editDetails,
                onAdd: list.hasValue && !_adding ? _add : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final store in shoppingStores)
                    TmsChip(
                      compact: true,
                      label: c.tr('shopping.stores.$store'),
                      selected: state.store == store,
                      onTap: () => _actions.store(store),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TmsChipRow(
              children: [
                for (final f in ShoppingFilter.values)
                  TmsChip(
                    label: c.tr('shopping.filters.${f.name}'),
                    count: items.where(f.matches).length,
                    selected: state.filter == f,
                    onTap: () => _actions.filter(f),
                  ),
              ],
            ),
            Expanded(
              child: !list.hasValue
                  ? Center(
                      child: list.hasError
                          ? DesignButton(
                              c.tr('workspaces.try_again'),
                              onPressed: () => ref.invalidate(provider),
                            )
                          : const CircularProgressIndicator(),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                      children: [
                        if (visible.isEmpty)
                          KitPop(
                            child: KitCard(
                              padding: const EdgeInsets.all(26),
                              child: Column(
                                children: [
                                  Text(
                                    c.tr('shopping.empty_title'),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.tr('shopping.empty_body'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          KitList(
                            key: ValueKey(state.filter),
                            children: [
                              for (final item in visible)
                                ShoppingRow(
                                  key: ValueKey(item.id),
                                  item: item,
                                  changing: _changing.contains(item.id),
                                  onAction: (action) =>
                                      _itemAction(item, action),
                                  onBought: () => _bought(item),
                                  onCart: () => _cart(item),
                                ),
                            ],
                          ),
                        if (demo) ...[
                          const SizedBox(height: 14),
                          const _LiveCard(),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveCard extends StatelessWidget {
  const _LiveCard();
  @override
  Widget build(BuildContext c) => KitCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      spacing: 12,
      children: [
        DesignAvatar('BO', size: 36, color: KitColor.avatar(7)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.tr('shopping.live_title'),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                c.tr('shopping.live_body'),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ],
          ),
        ),
        KitStatus(c.tr('shopping.live'), KitColor.progress, dot: true),
      ],
    ),
  );
}
