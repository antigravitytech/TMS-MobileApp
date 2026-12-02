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
                  KitMiniButton(
                    context.tr('alumni.live.edit_members'),
                    onPressed: busy
                        ? null
                        : () =>
                              _showMembersForm(context, workspaceId, committee),
                  ),
                ],
              ),
            ),
          ),
        DesignLabel(context.tr('alumni.live.cards_on_web')),
        const SizedBox(height: 12),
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

Future<bool> _confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.tr('workspaces.remove')),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.tr('workspaces.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.tr('workspaces.remove')),
          ),
        ],
      ),
    ) ==
    true;

Future<void> _showCommitteeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('alumni.live.add_committee'),
      builder: (_) => _AlumniNameForm(
        workspaceId: workspaceId,
        label: 'alumni.live.committee_name',
        save: (controller, name) => controller.addCommittee(name),
      ),
    );

Future<void> _showMembersForm(
  BuildContext context,
  String workspaceId,
  AlumniCommittee committee,
) => designSheet<void>(
  context,
  title: committee.name,
  builder: (_) =>
      _AlumniMembersForm(workspaceId: workspaceId, committee: committee),
);

/// Picks a committee's members from the workspace and one of them as lead.
class _AlumniMembersForm extends ConsumerStatefulWidget {
  const _AlumniMembersForm({
    required this.workspaceId,
    required this.committee,
  });

  final String workspaceId;
  final AlumniCommittee committee;

  @override
  ConsumerState<_AlumniMembersForm> createState() => _AlumniMembersFormState();
}

class _AlumniMembersFormState extends ConsumerState<_AlumniMembersForm> {
  late final _selected = {...widget.committee.memberIds};
  late String? _lead = widget.committee.lead.isEmpty
      ? null
      : widget.committee.lead;
  Object? _error;

  Future<void> _save() async {
    setState(() => _error = null);
    try {
      await ref
          .read(alumniDuesProvider(widget.workspaceId).notifier)
          .setCommitteeMembers(
            widget.committee,
            _selected.contains(_lead) ? _lead : null,
            _selected.toList(),
          );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(alumniMembersProvider(widget.workspaceId));
    final busy =
        ref.watch(alumniDuesProvider(widget.workspaceId)).value?.saving == true;
    return people.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _duesLoadFeedback(
        context,
        error,
        () => ref.invalidate(alumniMembersProvider(widget.workspaceId)),
      ),
      data: (people) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error case final error?)
            Semantics(
              liveRegion: true,
              child: DesignLabel(_duesError(context, error)),
            ),
          DesignLabel(context.tr('alumni.live.members_hint')),
          for (final person in people)
            CheckboxListTile(
              value: _selected.contains(person.id),
              title: Text(person.name),
              secondary: IconButton(
                tooltip: context.tr('alumni.pick_lead'),
                isSelected: _lead == person.id,
                icon: const Icon(TmsIcons.star),
                onPressed: () => setState(() {
                  _lead = person.id;
                  _selected.add(person.id);
                }),
              ),
              onChanged: (on) => setState(() {
                if (on == true) {
                  _selected.add(person.id);
                } else {
                  _selected.remove(person.id);
                }
              }),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : _save,
            child: Text(context.tr('workspaces.save')),
          ),
        ],
      ),
    );
  }
}
