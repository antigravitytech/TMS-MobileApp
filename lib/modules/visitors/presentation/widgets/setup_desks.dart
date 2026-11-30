part of '../visitor_setup_screen.dart';

class _Desks extends ConsumerWidget {
  const _Desks({required this.title});

  /// The workspace's name for desks, such as Departments.
  final String title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(deskSetupProvider);
    final desks = async.value;
    if (desks == null && !async.hasError) return const AdminLoading();
    if (desks == null) {
      return AdminError(
        message: deskError(context, async.error),
        onRetry: () => ref.invalidate(deskSetupProvider),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(title),
        DesignLabel(context.tr('visitors.setup.desks_intro')),
        if (desks.isEmpty) DesignLabel(context.tr('visitors.setup.desk_empty')),
        for (final d in desks)
          DesignCard(
            key: ValueKey(d.id),
            onTap: () => _editDesk(context, d),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  width: 52,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: DesignColor.purple.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    d.code,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: context.lavender,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          Flexible(
                            child: Text(
                              d.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (d.isDefault)
                            KitTag(context.tr('visitors.setup.default_tag')),
                        ],
                      ),
                      if (d.directions.isNotEmpty) DesignLabel(d.directions),
                    ],
                  ),
                ),
                for (final r in d.receivers.take(3))
                  DesignAvatar(
                    kitPerson(r.$2).$1,
                    color: kitPerson(r.$2).$2,
                    size: 28,
                  ),
              ],
            ),
          ),
        DesignButton(
          context.tr('visitors.setup.new_desk'),
          icon: TmsIcons.add,
          secondary: true,
          onPressed: () => _editDesk(context, null),
        ),
      ],
    );
  }
}

Future<void> _editDesk(BuildContext context, DeskSetup? desk) =>
    designSheet<void>(
      context,
      title: context.tr(
        desk == null ? 'visitors.setup.new_desk' : 'visitors.setup.edit_desk',
      ),
      builder: (_) => _DeskForm(desk: desk),
    );

class _DeskForm extends ConsumerStatefulWidget {
  const _DeskForm({this.desk});
  final DeskSetup? desk;
  @override
  ConsumerState<_DeskForm> createState() => _DeskFormState();
}

class _DeskFormState extends ConsumerState<_DeskForm> {
  late final _name = TextEditingController(text: widget.desk?.name);
  late final _code = TextEditingController(text: widget.desk?.code);
  late final _directions = TextEditingController(text: widget.desk?.directions);
  late final _receivers = [...?widget.desk?.receivers];
  late var _default = widget.desk?.isDefault ?? false;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _directions.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() write, String toast) async {
    setState(() => _busy = true);
    try {
      await write();
      if (!mounted) return;
      Navigator.pop(context);
      designToast(context, toast);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _setupError(context, error);
    }
  }

  Future<void> _save() async {
    final desk = DeskSetup(
      id: widget.desk?.id,
      name: _name.text.trim(),
      code: _code.text.trim().toUpperCase(),
      directions: _directions.text.trim(),
      receivers: _receivers,
      isDefault: _default,
    );
    final error = deskSetupError(desk);
    if (error != null) return setState(() => _error = context.tr(error));
    await _run(
      () => ref.read(deskSetupProvider.notifier).save(desk),
      context.tr('visitors.setup.desk_saved'),
    );
  }

  Future<void> _remove() async {
    final desk = widget.desk!;
    if (!await showTmsConfirmDialog(
      context,
      title: context.tr('visitors.setup.remove_desk'),
      message: context.tr('visitors.setup.remove_desk_body'),
      confirmLabel: context.tr('visitors.setup.remove_desk'),
      icon: TmsIcons.delete,
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    await _run(
      () => ref.read(deskSetupProvider.notifier).delete(desk),
      context.tr('visitors.setup.desk_removed'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(routineTargetsProvider).value?.people ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: context.tr('visitors.setup.desk_name'),
          controller: _name,
        ),
        TmsTextField(
          label: context.tr('visitors.setup.desk_code'),
          hint: 'FIN',
          controller: _code,
        ),
        DesignLabel(context.tr('visitors.setup.desk_code_hint')),
        TmsTextField(
          label: context.tr('visitors.setup.directions'),
          hint: context.tr('visitors.setup.directions_hint'),
          controller: _directions,
        ),
        TmsFormSection(
          label: context.tr('visitors.setup.receivers'),
          child: people.isEmpty
              ? const LinearProgressIndicator()
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in people)
                      TmsChip(
                        label: p.$2,
                        compact: true,
                        selected: _receivers.any((r) => r.$1 == p.$1),
                        onTap: () => setState(() {
                          if (_receivers.any((r) => r.$1 == p.$1)) {
                            _receivers.removeWhere((r) => r.$1 == p.$1);
                          } else {
                            _receivers.add(p);
                          }
                        }),
                      ),
                  ],
                ),
        ),
        DesignSection(
          children: [
            AdminSwitch(
              title: context.tr('visitors.setup.default'),
              value: _default,
              onChanged: (v) => setState(() => _default = v),
            ),
          ],
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: DesignColor.red)),
        TmsButton(
          label: context.tr('visitors.setup.save_desk'),
          busy: _busy,
          onPressed: _save,
        ),
        if (widget.desk != null && !widget.desk!.isDefault)
          TextButton.icon(
            onPressed: _busy ? null : _remove,
            style: TextButton.styleFrom(foregroundColor: DesignColor.red),
            icon: const Icon(TmsIcons.delete, size: 18),
            label: Text(context.tr('visitors.setup.remove_desk')),
          ),
      ],
    );
  }
}
