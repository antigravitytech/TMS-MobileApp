part of '../live_estate_screen.dart';

Future<void> _showGatePassForm(
  BuildContext context,
  String workspaceId, {
  bool walkIn = false,
}) => designSheet<void>(
  context,
  title: context.tr(walkIn ? 'estate.gate.walk_in' : 'estate.new_pass_title'),
  builder: (_) => _GatePassForm(workspaceId: workspaceId, walkIn: walkIn),
);

Future<void> _showFindPass(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('estate.gate.find_code'),
      builder: (_) => _FindPassForm(workspaceId: workspaceId),
    );

/// A new pass for a resident's guest, or a walk-in at the gate. After
/// saving it shows the code to share with the guest.
class _GatePassForm extends ConsumerStatefulWidget {
  const _GatePassForm({required this.workspaceId, required this.walkIn});

  final String workspaceId;
  final bool walkIn;

  @override
  ConsumerState<_GatePassForm> createState() => _GatePassFormState();
}

class _GatePassFormState extends ConsumerState<_GatePassForm> {
  final _name = TextEditingController();
  final _purpose = TextEditingController();
  var _party = 1;
  var _tomorrow = false;
  String? _desk;
  Object? _error;
  VisitPass? _created;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _purpose.dispose();
    super.dispose();
  }

  Future<void> _save(List<VisitorDesk> desks) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _saving = true;
    });
    final gate = ref.read(estateGateProvider(widget.workspaceId).notifier);
    final desk =
        _desk ??
        desks.where((d) => d.isDefault).firstOrNull?.id ??
        desks.firstOrNull?.id;
    try {
      final now = DateTime.now();
      final pass = widget.walkIn
          ? await gate.walkIn(
              name: _name.text,
              purpose: _purpose.text,
              deskId: desk,
              partySize: _party,
            )
          : await gate.invite(
              name: _name.text,
              day: DateTime(now.year, now.month, now.day + (_tomorrow ? 1 : 0)),
              purpose: _purpose.text,
              deskId: desk,
              partySize: _party,
            );
      if (!mounted) return;
      if (widget.walkIn) {
        designToast(context, context.tr('estate.gate.walk_in_sent'));
        Navigator.pop(context);
      } else {
        setState(() => _created = pass);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    if (created != null) {
      return Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesignLabel(
            context.tr(
              'visitors.invite_ready',
              namedArgs: {'name': created.guest},
            ),
          ),
          SelectableText(
            created.code,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          ),
          DesignLabel(context.tr('estate.share_hint')),
          TmsButton(
            label: context.tr('visitors.copy_code'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: created.code));
              if (context.mounted) {
                designToast(context, context.tr('visitors.invite_code_copied'));
              }
            },
          ),
        ],
      );
    }
    final desks =
        ref.watch(estateGateProvider(widget.workspaceId)).value?.desks ??
        const <VisitorDesk>[];
    final desk = _desk ?? desks.where((d) => d.isDefault).firstOrNull?.id;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_gateError(context, error)),
          ),
        TmsTextField(
          label: context.tr('visitors.guests_name'),
          hint: context.tr('estate.who_hint'),
          controller: _name,
          enabled: !_saving,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.next,
        ),
        TmsFormSection(
          label: context.tr('estate.gate.party_size'),
          child: Row(
            children: [
              IconButton(
                tooltip: context.tr('estate.gate.fewer'),
                onPressed: _party > 1 && !_saving
                    ? () => setState(() => _party--)
                    : null,
                icon: const Icon(TmsIcons.minus, size: 18),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '$_party',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.tr('estate.gate.more'),
                onPressed: _party < 50 && !_saving
                    ? () => setState(() => _party++)
                    : null,
                icon: const Icon(TmsIcons.add, size: 18),
              ),
            ],
          ),
        ),
        if (desks.length > 1)
          TmsFormSection(
            label: context.tr('estate.gate.desk'),
            child: TmsChipRow(
              padding: 0,
              children: [
                for (final d in desks)
                  TmsChip(
                    label: d.name,
                    selected: desk == d.id,
                    onTap: _saving ? null : () => setState(() => _desk = d.id),
                  ),
              ],
            ),
          ),
        if (!widget.walkIn)
          TmsFormSection(
            label: context.tr('estate.when'),
            child: TmsChipRow(
              padding: 0,
              children: [
                for (final tomorrow in const [false, true])
                  TmsChip(
                    label: context.tr(
                      tomorrow ? 'estate.gate.tomorrow' : 'estate.days.today',
                    ),
                    selected: _tomorrow == tomorrow,
                    onTap: _saving
                        ? null
                        : () => setState(() => _tomorrow = tomorrow),
                  ),
              ],
            ),
          ),
        TmsTextField(
          label: context.tr('visitors.purpose'),
          controller: _purpose,
          enabled: !_saving,
          maxLength: 140,
        ),
        if (!widget.walkIn) DesignLabel(context.tr('estate.share_hint')),
        TmsButton(
          label: context.tr(
            widget.walkIn ? 'estate.gate.let_in' : 'estate.create_code',
          ),
          busy: _saving,
          onPressed: () => _save(desks),
        ),
      ],
    );
  }
}

/// The gate desk types the code a guest shows and sees their pass.
class _FindPassForm extends ConsumerStatefulWidget {
  const _FindPassForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_FindPassForm> createState() => _FindPassFormState();
}

class _FindPassFormState extends ConsumerState<_FindPassForm> {
  final _code = TextEditingController();
  String? _found;
  Object? _error;
  var _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    if (_code.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _found = null;
    });
    try {
      final pass = await ref
          .read(estateGateProvider(widget.workspaceId).notifier)
          .find(_code.text);
      if (mounted) setState(() => _found = pass.id);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _found == null
        ? null
        : ref
              .watch(estateGateProvider(widget.workspaceId))
              .value
              ?.passes
              .where((p) => p.id == _found)
              .firstOrNull;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TmsTextField(
          label: context.tr('estate.gate_code'),
          hint: 'EST-4K7Q',
          controller: _code,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _find(),
        ),
        TmsButton(
          label: context.tr('estate.gate.find'),
          busy: _busy,
          onPressed: _find,
        ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_gateError(context, error)),
          ),
        if (found != null)
          _GatePassCard(workspaceId: widget.workspaceId, pass: found),
      ],
    );
  }
}
