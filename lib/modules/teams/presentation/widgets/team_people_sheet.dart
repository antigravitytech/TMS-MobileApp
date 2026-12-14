part of 'team_admin_sheets.dart';

/// The team's people, with remove for everyone but the lead, and Add.
class _TeamPeople extends ConsumerStatefulWidget {
  const _TeamPeople(this.teamId);
  final String teamId;
  @override
  ConsumerState<_TeamPeople> createState() => _TeamPeopleState();
}

class _TeamPeopleState extends ConsumerState<_TeamPeople> {
  var _adding = <String>{};
  var _busy = false;

  Future<void> _run(Future<void> Function() write, String toast) async {
    setState(() => _busy = true);
    try {
      await write();
      if (mounted) designToast(context, toast);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(teamDetailProvider(widget.teamId)).value;
    if (team == null) return const LinearProgressIndicator();
    final notifier = ref.read(teamDetailProvider(widget.teamId).notifier);
    final inTeam = {for (final m in team.members) m.userId};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignSection(
          children: [
            for (final m in team.members)
              DesignTile(
                icon: m.lead ? TmsIcons.crown : TmsIcons.person,
                title: m.name,
                subtitle: m.lead ? context.tr('teams.detail.lead') : m.title,
                trailing: m.lead
                    ? null
                    : TmsIconAction(
                        icon: TmsIcons.removePerson,
                        tooltip: context.tr(
                          'teams.admin.remove',
                          namedArgs: {'name': m.name},
                        ),
                        onTap: _busy
                            ? null
                            : () => _run(
                                () => notifier.removeMember(m),
                                context.tr(
                                  'teams.admin.removed',
                                  namedArgs: {'name': m.name},
                                ),
                              ),
                      ),
              ),
          ],
        ),
        TmsMemberPicker(
          title: context.tr('teams.admin.add_people'),
          people: [
            for (final p in _people(ref))
              if (!inTeam.contains(p.id)) p,
          ],
          selected: _adding,
          placeholder: context.tr('teams.new.add_members'),
          onChanged: (ids) => setState(() => _adding = ids),
        ),
        TmsButton(
          label: context.plural('teams.admin.add_count', _adding.length),
          busy: _busy,
          onPressed: _adding.isEmpty
              ? null
              : () async {
                  final ids = {..._adding};
                  await _run(
                    () => notifier.addMembers(ids),
                    context.plural('teams.admin.added', ids.length),
                  );
                  if (mounted) setState(() => _adding = {});
                },
        ),
      ],
    );
  }
}
