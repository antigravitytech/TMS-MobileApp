part of '../front_desk_screen.dart';

Future<void> showWalkInSheet(BuildContext context) => designSheet<void>(
  context,
  title: context.tr('visitors.desk.walk_in'),
  builder: (_) => const _WalkIn(),
);

class _WalkIn extends ConsumerStatefulWidget {
  const _WalkIn();
  @override
  ConsumerState<_WalkIn> createState() => _WalkInState();
}

class _WalkInState extends ConsumerState<_WalkIn> {
  final _name = TextEditingController();
  final _purpose = TextEditingController();
  var _party = 1;
  String? _desk;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _purpose.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return setState(() => _error = context.tr('visitors.desk.need_name'));
    }
    setState(() => _busy = true);
    final now = DateTime.now();
    try {
      final pass = await ref
          .read(frontDeskProvider.notifier)
          .walkIn(
            (
              name: name,
              day: DateTime(now.year, now.month, now.day),
              purpose: _purpose.text.trim(),
            ),
            deskId: _desk,
            partySize: _party,
          );
      if (!mounted) return;
      Navigator.pop(context);
      designToast(
        context,
        context.tr(
          'visitors.desk.done.arrive',
          namedArgs: {
            'name': pass.guest.split(' ').first,
            'host': pass.host.isEmpty
                ? context.tr('visitors.desk.the_host')
                : pass.host.split(' ').first,
          },
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, deskError(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final desks = ref.watch(visitorDesksProvider).value ?? const [];
    final picked =
        _desk ??
        desks.where((d) => d.isDefault).firstOrNull?.id ??
        desks.firstOrNull?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        DesignLabel(context.tr('visitors.desk.walk_in_hint')),
        TmsTextField(
          label: context.tr('visitors.desk.guest_name'),
          controller: _name,
          autofocus: true,
          errorText: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        TmsTextField(
          label: context.tr('visitors.desk.purpose'),
          hint: context.tr('visitors.desk.purpose_hint'),
          controller: _purpose,
        ),
        TmsFormSection(
          label: context.tr('visitors.desk.party'),
          child: Row(
            children: [
              KitIconButton(
                icon: TmsIcons.minus,
                tooltip: context.tr('visitors.desk.party'),
                onPressed: () =>
                    setState(() => _party = (_party - 1).clamp(1, 50)),
              ),
              Expanded(
                child: Text(
                  '$_party',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              KitIconButton(
                icon: TmsIcons.add,
                tooltip: context.tr('visitors.desk.party'),
                onPressed: () =>
                    setState(() => _party = (_party + 1).clamp(1, 50)),
              ),
            ],
          ),
        ),
        if (desks.length > 1)
          TmsFormSection(
            label: context.tr('visitors.desk.desk'),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in desks)
                  TmsChip(
                    label: d.name,
                    compact: true,
                    selected: picked == d.id,
                    onTap: () => setState(() => _desk = d.id),
                  ),
              ],
            ),
          ),
        TmsButton(
          label: context.tr('visitors.desk.create'),
          busy: _busy,
          trailingIcon: TmsIcons.send,
          onPressed: _create,
        ),
      ],
    );
  }
}
