part of '../live_church_screen.dart';

/// Posts a unit notice, optionally marked urgent.
class _UnitNoticeForm extends ConsumerStatefulWidget {
  const _UnitNoticeForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitNoticeForm> createState() => _UnitNoticeFormState();
}

class _UnitNoticeFormState extends ConsumerState<_UnitNoticeForm> {
  final _text = TextEditingController();
  var _urgent = false;
  Object? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_error case final error?) DesignLabel(_churchError(context, error)),
      TextField(
        controller: _text,
        autofocus: true,
        maxLines: 3,
        decoration: InputDecoration(
          labelText: context.tr('church.live.notice'),
        ),
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: _urgent,
        title: Text(context.tr('church.live.urgent')),
        onChanged: (v) => setState(() => _urgent = v),
      ),
      FilledButton(
        onPressed: () async {
          setState(() => _error = null);
          try {
            await ref
                .read(churchServicesProvider(widget.workspaceId).notifier)
                .postUnitNotice(widget.unit, _text.text, _urgent);
            if (context.mounted) Navigator.pop(context);
          } on Exception catch (error) {
            if (mounted) setState(() => _error = error);
          }
        },
        child: Text(context.tr('specials.post')),
      ),
    ],
  );
}

/// Adds a duty on a day, optionally assigned to a member.
class _UnitDutyForm extends ConsumerStatefulWidget {
  const _UnitDutyForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitDutyForm> createState() => _UnitDutyFormState();
}

class _UnitDutyFormState extends ConsumerState<_UnitDutyForm> {
  final _duty = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _person;
  Object? _error;

  @override
  void dispose() {
    _duty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final members =
        ref.watch(churchMembersProvider(widget.workspaceId)).value ??
        const <({String id, String name})>[];
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?) DesignLabel(_churchError(context, error)),
        TextField(
          controller: _duty,
          autofocus: true,
          decoration: InputDecoration(
            labelText: context.tr('church.live.duty'),
          ),
        ),
        OutlinedButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null) setState(() => _date = picked);
          },
          child: Text(
            DateFormat.yMMMEd(context.locale.toString()).format(_date),
          ),
        ),
        DropdownButtonFormField<String?>(
          initialValue: _person,
          decoration: InputDecoration(
            labelText: context.tr('church.live.member'),
          ),
          items: [
            DropdownMenuItem(child: Text(context.tr('church.live.anyone'))),
            for (final m in members)
              DropdownMenuItem(value: m.id, child: Text(m.name)),
          ],
          onChanged: (id) => setState(() => _person = id),
        ),
        FilledButton(
          onPressed: () async {
            setState(() => _error = null);
            try {
              await ref
                  .read(churchServicesProvider(widget.workspaceId).notifier)
                  .addDuty(
                    widget.unit,
                    date: _date,
                    duty: _duty.text,
                    personId: _person,
                  );
              if (context.mounted) Navigator.pop(context);
            } on Exception catch (error) {
              if (mounted) setState(() => _error = error);
            }
          },
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}

/// Picks a unit's members and its leader (managers only).
class _UnitMembersForm extends ConsumerStatefulWidget {
  const _UnitMembersForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitMembersForm> createState() => _UnitMembersFormState();
}

class _UnitMembersFormState extends ConsumerState<_UnitMembersForm> {
  late final _selected = {...widget.unit.memberIds};
  late String? _leader = widget.unit.leaderId;
  Object? _error;

  @override
  Widget build(BuildContext context) {
    final members =
        ref.watch(churchMembersProvider(widget.workspaceId)).value ??
        const <({String id, String name})>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?) DesignLabel(_churchError(context, error)),
        DesignLabel(context.tr('church.live.unit_members_hint')),
        for (final m in members)
          CheckboxListTile(
            value: _selected.contains(m.id),
            title: Text(m.name),
            secondary: IconButton(
              tooltip: context.tr('church.live.make_leader'),
              isSelected: _leader == m.id,
              icon: const Icon(TmsIcons.star),
              onPressed: () => setState(() {
                _leader = m.id;
                _selected.add(m.id);
              }),
            ),
            onChanged: (on) => setState(
              () => on == true ? _selected.add(m.id) : _selected.remove(m.id),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            setState(() => _error = null);
            try {
              await ref
                  .read(churchServicesProvider(widget.workspaceId).notifier)
                  .setUnitMembers(
                    widget.unit,
                    _selected.contains(_leader) ? _leader : null,
                    _selected.toList(),
                  );
              if (context.mounted) Navigator.pop(context);
            } on Exception catch (error) {
              if (mounted) setState(() => _error = error);
            }
          },
          child: Text(context.tr('workspaces.save')),
        ),
      ],
    );
  }
}
