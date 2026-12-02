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
  String? _desk, _host;
  String _phone = '';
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
    if (name.length < 2 || name.length > 80 || _phone.length > 20) {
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
            hostId: _host,
            phone: _phone.trim(),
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
    final people = ref.watch(routineTargetsProvider).value?.people ?? const [];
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
        TmsTextField(
          label: context.tr('visitors.public.phone'),
          keyboardType: TextInputType.phone,
          onChanged: (value) => _phone = value,
        ),
        if (people.isNotEmpty)
          TmsFormSection(
            label: context.tr('visitors.public.host'),
            child: Wrap(
              spacing: DesignSpace.label,
              children: [
                for (final person in people)
                  TmsChip(
                    label: person.$2,
                    selected: person.$1 == _host,
                    onTap: () => setState(
                      () => _host = person.$1 == _host ? null : person.$1,
                    ),
                  ),
              ],
            ),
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
