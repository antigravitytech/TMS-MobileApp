part of '../live_alumni_dues_screen.dart';

/// Live Committees tab: board columns with their lead, members and cards.
class _LiveAlumniCommittees extends ConsumerWidget {
  const _LiveAlumniCommittees({
    required this.workspaceId,
    required this.committees,
    required this.busy,
  });

  final String workspaceId;
  final List<AlumniCommittee> committees;
  final bool busy;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Exception catch (error) {
      if (context.mounted) designToast(context, _duesError(context, error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(alumniDuesProvider(workspaceId).notifier);
    final people = ref.watch(alumniMembersProvider(workspaceId)).value ?? [];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        specialIntro(context, 'alumni.committees_intro'),
        if (committees.isEmpty) const SpecialEmpty('committees'),
        for (final (i, committee) in committees.indexed)
          Padding(
            key: ValueKey(committee.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: KitCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      SpecialInitialTile(
                        committee.name.characters.first,
                        specialTints[i % specialTints.length],
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              committee.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              context.plural(
                                committee.lead.isEmpty
                                    ? 'alumni.no_lead'
                                    : 'alumni.lead',
                                committee.memberIds.length,
                                namedArgs: {'name': committee.leadName(people)},
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('alumni.live.remove_committee'),
                        icon: const Icon(TmsIcons.delete, size: 17),
                        onPressed: busy
                            ? null
                            : () async {
                                if (await _confirm(
                                      context,
                                      context.tr(
                                        'alumni.live.remove_committee_confirm',
                                        namedArgs: {'name': committee.name},
                                      ),
                                    ) &&
                                    context.mounted) {
                                  await _run(
                                    context,
                                    () => controller.removeCommittee(committee),
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                  if (committee.members(people) case final names
                      when names.isNotEmpty)
                    DesignLabel(names.join(', ')),
                  for (final card in committee.cards)
                    Row(
                      key: ValueKey('${committee.id}-${card.index}'),
                      children: [
                        Expanded(child: Text(card.title)),
                        IconButton(
                          tooltip: context.tr('alumni.live.remove_card'),
                          icon: const Icon(TmsIcons.close, size: 16),
                          onPressed: busy
                              ? null
                              : () => _run(
                                  context,
                                  () => controller.removeCard(committee, card),
                                ),
                        ),
                      ],
                    ),
                  if (committee.cards.isEmpty)
                    DesignLabel(context.tr('alumni.live.no_todos')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      KitMiniButton(
                        context.tr('alumni.live.add_todo'),
                        onPressed: busy
                            ? null
                            : () => _showTodoForm(
                                context,
                                workspaceId,
                                committee,
                              ),
                      ),
                      KitMiniButton(
                        context.tr('alumni.live.edit_members'),
                        onPressed: busy
                            ? null
                            : () => _showMembersForm(
                                context,
                                workspaceId,
                                committee,
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        SizedBox(height: DesignSpace.item),
        DesignButton(
          context.tr('alumni.live.add_committee'),
          secondary: true,
          onPressed: busy
              ? null
              : () => _showCommitteeForm(context, workspaceId),
        ),
      ],
    );
  }
}
