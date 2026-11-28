part of '../live_church_screen.dart';

Future<void> _showUnitForm(
  BuildContext context,
  String workspaceId, [
  ChurchUnit? unit,
]) => designSheet<void>(
  context,
  title: context.tr(
    unit == null ? 'church.live.add_unit' : 'church.live.edit_unit',
  ),
  builder: (_) => _ChurchFieldsForm(
    workspaceId: workspaceId,
    fields: [
      ('church.live.unit_name', unit?.name ?? '', TextInputType.text),
      ('church.live.meets', unit?.meets ?? '', TextInputType.text),
      ('church.live.description', unit?.description ?? '', TextInputType.text),
    ],
    save: (space, values, [_]) => space.saveUnit(
      existing: unit,
      name: values[0],
      meets: values[1],
      description: values[2],
    ),
  ),
);

/// Notices and duties for a unit's leader or a manager; members, edit and
/// remove for managers.
class _UnitTools extends ConsumerWidget {
  const _UnitTools({
    required this.workspaceId,
    required this.unit,
    required this.manage,
    required this.busy,
  });

  final String workspaceId;
  final ChurchUnit unit;
  final bool manage, busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final space = ref.read(churchServicesProvider(workspaceId).notifier);
    final names = {
      for (final m
          in ref.watch(churchMembersProvider(workspaceId)).value ??
              const <({String id, String name})>[])
        m.id: m.name,
    };
    final locale = context.locale.toString();
    Future<void> run(Future<void> Function() step) async {
      try {
        await step();
      } on Exception catch (error) {
        if (context.mounted) designToast(context, _churchError(context, error));
      }
    }

    Widget remove(String label, Future<void> Function() step) => IconButton(
      tooltip: context.tr('workspaces.remove'),
      icon: const Icon(TmsIcons.close, size: 16),
      onPressed: busy ? null : () => run(step),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 20),
        for (final notice in unit.notices)
          Row(
            key: ValueKey(notice.id),
            children: [
              Expanded(
                child: Text(
                  notice.urgent
                      ? '${context.tr('church.live.urgent')} · ${notice.text}'
                      : notice.text,
                ),
              ),
              remove(
                notice.text,
                () => space.removeUnitNotice(unit, notice.id),
              ),
            ],
          ),
        for (final duty in unit.duties)
          Row(
            key: ValueKey(duty.id),
            children: [
              Expanded(
                child: Text(
                  [
                    DateFormat.MMMEd(locale).format(duty.date),
                    duty.duty,
                    ?names[duty.personId],
                  ].join(' · '),
                ),
              ),
              remove(duty.duty, () => space.removeDuty(unit, duty.id)),
            ],
          ),
        Wrap(
          spacing: 6,
          children: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => designSheet<void>(
                      context,
                      title: context.tr('church.live.post_notice'),
                      builder: (_) =>
                          _UnitNoticeForm(workspaceId: workspaceId, unit: unit),
                    ),
              child: Text(context.tr('church.live.post_notice')),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => designSheet<void>(
                      context,
                      title: context.tr('church.live.add_duty'),
                      builder: (_) =>
                          _UnitDutyForm(workspaceId: workspaceId, unit: unit),
                    ),
              child: Text(context.tr('church.live.add_duty')),
            ),
            if (manage) ...[
              TextButton(
                onPressed: busy
                    ? null
                    : () => designSheet<void>(
                        context,
                        title: unit.name,
                        builder: (_) => _UnitMembersForm(
                          workspaceId: workspaceId,
                          unit: unit,
                        ),
                      ),
                child: Text(context.tr('church.live.unit_members')),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => _showUnitForm(context, workspaceId, unit),
                child: Text(context.tr('church.live.edit_unit')),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => _confirmAnd(
                        context,
                        unit.name,
                        () => space.deleteUnit(unit),
                      ),
                child: Text(context.tr('workspaces.remove')),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
