import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/family_home_actions.dart';
import '../application/family_quick_add.dart';
import '../data/family_home_api.dart';
import '../data/family_home_records.dart';
import '../data/kid_home_data.dart';
import 'widgets/family_home_input.dart';

class LiveFamilyTaskScreen extends ConsumerWidget {
  const LiveFamilyTaskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directory = ref.watch(accountWorkspacesProvider);
    final workspace = ref.watch(activeLiveWorkspaceProvider);
    final home = workspace?.kind == 'family'
        ? ref.watch(liveHomeProvider(workspace!))
        : null;
    final current = home?.isReloading == true ? null : home?.value;
    if (workspace == null ||
        current == null ||
        familyHomeRole(current.data) != FamilyHomeRole.parent) {
      return DesignPage(
        title: context.tr('workspace_quick_add.label'),
        children: [
          if ((home?.isLoading == true || directory.isLoading) &&
              current == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            DesignLabel(context.tr('family_home.parent_required')),
            if (directory.hasError)
              DesignButton(
                context.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(accountWorkspacesProvider),
              ),
            if (workspace != null &&
                (home?.hasError == true ||
                    current?.data.failed.contains('context') == true))
              DesignButton(
                context.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(liveHomeProvider(workspace)),
              ),
            DesignButton(
              context.tr('common.home'),
              onPressed: () => TmsRoute.home.reset(context),
            ),
          ],
        ],
      );
    }
    final type = context.routeData.queryParams.getString('type', '');
    final kind =
        FamilyQuickKind.values.where((kind) => kind.name == type).firstOrNull ??
        FamilyQuickKind.chore;
    return _QuickForm(
      key: ValueKey((workspace.id, kind)),
      workspace: workspace,
      kind: kind,
    );
  }
}

class _QuickForm extends ConsumerStatefulWidget {
  const _QuickForm({super.key, required this.workspace, required this.kind});
  final AccountWorkspace workspace;
  final FamilyQuickKind kind;

  @override
  ConsumerState<_QuickForm> createState() => _QuickFormState();
}

class _QuickFormState extends ConsumerState<_QuickForm> {
  final _title = TextEditingController();
  final _number = TextEditingController();
  final _store = TextEditingController();
  final _category = TextEditingController();
  String? _person;
  String _due = 'today', _schoolKind = 'hw';
  DateTime? _date;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.kind == FamilyQuickKind.chore) _number.text = '10';
  }

  @override
  void dispose() {
    _title.dispose();
    _number.dispose();
    _store.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final actions = ref.read(
      familyHomeActionsProvider(widget.workspace).notifier,
    );
    try {
      await actions.create(
        FamilyQuickDraft(
          kind: widget.kind,
          title: _title.text,
          number: _number.text,
          personId: _person,
          dueCode: _due,
          date: _date,
          schoolKind: _schoolKind,
          store: _store.text,
          category: _category.text,
        ),
      );
      if (!mounted) return;
      designToast(context, context.tr('family_home.quick_saved'));
      if (!await context.router.maybePop() && mounted) {
        TmsRoute.home.reset(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Widget _field(
    BuildContext context,
    TextEditingController controller,
    String key, {
    bool enabled = true,
    TextInputType? keyboardType,
  }) => TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: keyboardType,
    decoration: InputDecoration(labelText: context.tr(key)),
  );

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final workspace = widget.workspace;
    final busy = ref.watch(familyHomeActionsProvider(workspace));
    final dashboard = ref.watch(liveHomeProvider(workspace));
    final home = dashboard.value;
    final members = kind.usesPeople
        ? ref.watch(familyHomeMembersProvider(workspace.id))
        : null;
    final people = familyHouseholdRecords(
      members?.value ?? const [],
      home?.data.object('workspace'),
    ).where((person) => kind.canAssign(person)).toList();
    final ready =
        !busy &&
        !dashboard.isLoading &&
        (!kind.usesPeople || members?.hasValue == true);
    return DesignPage(
      title: context.tr(kind.label),
      leading: DesignIcon(
        icon: TmsIcons.close,
        label: context.tr('common.back'),
        onPressed: () => context.router.maybePop(),
      ),
      footer: DesignButton(
        context.tr('family_home.quick_save'),
        onPressed: ready ? _save : null,
      ),
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(familyHomeError(context, error)),
          ),
        _field(context, _title, 'family_home.quick_title', enabled: !busy),
        if (kind.usesPeople)
          if (members?.hasError == true && members?.hasValue != true)
            DesignButton(
              context.tr('workspaces.try_again'),
              onPressed: () =>
                  ref.invalidate(familyHomeMembersProvider(workspace.id)),
            )
          else if (members?.hasValue != true)
            const Center(child: CircularProgressIndicator())
          else
            FamilyPersonField(
              people: people,
              optional: !kind.needsPerson,
              selected: _person,
              onChanged: busy ? null : (id) => setState(() => _person = id),
            ),
        if (kind == FamilyQuickKind.school)
          _choice(
            context,
            'family_home.school_type',
            _schoolKind,
            familySchoolKinds,
            (value) => context.tr('school.type_$value'),
            busy ? null : (value) => setState(() => _schoolKind = value!),
          ),
        if (kind == FamilyQuickKind.chore) ...[
          _choice(
            context,
            'chores.due',
            _due,
            const ['today', 'tomorrow', 'week'],
            (value) => context.tr('chores.dues.$value'),
            busy ? null : (value) => setState(() => _due = value!),
          ),
          _field(
            context,
            _number,
            'family.points',
            enabled: !busy,
            keyboardType: TextInputType.number,
          ),
        ],
        if (kind.usesMoney)
          _field(
            context,
            _number,
            kind == FamilyQuickKind.bill
                ? 'bills.amount_hint'
                : 'family_home.cash_optional',
            enabled: !busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        if (kind.usesDate)
          OutlinedButton.icon(
            icon: const Icon(TmsIcons.calendar),
            label: Text(
              _date == null
                  ? context.tr('family_home.due_optional')
                  : MaterialLocalizations.of(context).formatMediumDate(_date!),
            ),
            onPressed: busy
                ? null
                : () async {
                    final date = await pickWorkspaceDate(context, _date);
                    if (mounted && date != null) setState(() => _date = date);
                  },
          ),
        if (kind == FamilyQuickKind.shopping) ...[
          _field(
            context,
            _number,
            'family_home.shopping_quantity',
            enabled: !busy,
            keyboardType: TextInputType.number,
          ),
          _field(
            context,
            _category,
            'family_home.shopping_category',
            enabled: !busy,
          ),
          _field(context, _store, 'family_home.shopping_store', enabled: !busy),
        ],
      ],
    );
  }

  Widget _choice(
    BuildContext context,
    String label,
    String selected,
    List<String> choices,
    String Function(String) text,
    ValueChanged<String?>? onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: selected,
    decoration: InputDecoration(labelText: context.tr(label)),
    items: [
      for (final choice in choices)
        DropdownMenuItem(value: choice, child: Text(text(choice))),
    ],
    onChanged: onChanged,
  );
}
