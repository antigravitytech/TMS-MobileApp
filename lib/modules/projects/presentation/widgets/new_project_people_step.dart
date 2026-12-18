import '../../../../shared/widgets/tms_member_picker.dart';
import '../../application/project_members_controller.dart';
import 'new_project_ui.dart';
import 'project_people_fields.dart';

/// The team, the people invited and who confirms the work.
class PeopleStep extends ConsumerWidget {
  const PeopleStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newProjectProvider);
    final d = state.draft;
    final n = ref.read(newProjectProvider.notifier);
    final people = ref.watch(newProjectPeopleProvider);
    final loading = ref.watch(projectPeopleProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsFormSection(
          label: context.tr('project.new.from_workspace'),
          child: loading.hasError
              ? ProjectNote(
                  context.tr('projects.wizard.people_failed'),
                  actions: [
                    KitMiniButton(
                      context.tr('workspaces.try_again'),
                      onPressed: () => ref.invalidate(projectPeopleProvider),
                    ),
                  ],
                )
              : TmsMemberPicker(
                  title: context.tr('project.new.from_workspace'),
                  people: people.everyone,
                  selected: {...d.teamIds},
                  meId: state.me,
                  enabled: !loading.isLoading,
                  onChanged: (ids) => n.setTeam([...ids]),
                ),
        ),
        TmsFormSection(
          label: context.tr('project.new.by_email'),
          child: InviteByEmail(
            key: ValueKey(d.mode),
            mode: d.mode,
            onInvite: (emails, role) async {
              n.invite(emails, role, people.byEmail);
              return const {};
            },
          ),
        ),
        DesignSection(
          children: [
            for (final m in d.team)
              _Member(m, key: ValueKey(m.id), people: people),
            for (final i in d.invites)
              _Invited(i.email, i.role, key: ValueKey(i.email)),
          ],
        ),
        TmsFormSection(
          label: context.tr('project.cf.title'),
          child: ConfirmersField(
            people: d.workers,
            selected: state.chosen,
            everyone: d.everyone,
            mode: d.mode,
            nameOf: people.nameOf,
            photoOf: people.photoOf,
            onChanged: (ids) => n.change((d) => d.copyWith(confirmers: ids)),
            onEveryone: (all) => n.change((d) => d.copyWith(everyone: all)),
          ),
        ),
        RoleGuide(d.mode),
      ],
    );
  }
}

class _Member extends ConsumerWidget {
  const _Member(this.member, {super.key, required this.people});
  final DraftPerson member;
  final NewProjectPeople people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final n = ref.read(newProjectProvider.notifier);
    final m = member;
    final name = people.nameOf(m.id);
    final detail = people.detailOf(m.id);
    final owner = m.id == d.owner;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            children: [
              PersonFace(name, photo: people.photoOf(m.id)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.id == people.me
                          ? '$name · ${context.tr('project.new.you')}'
                          : name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (detail.isNotEmpty) DesignLabel(detail),
                  ],
                ),
              ),
              if (!owner) ...[
                if (m.role == 'project_manager')
                  KitIconButton(
                    icon: TmsIcons.crown,
                    tooltip: context.tr('project.people.make_owner'),
                    onPressed: () => n.makeOwner(m.id),
                  ),
                KitIconButton(
                  icon: TmsIcons.close,
                  tooltip: context.tr('project.people.remove'),
                  onPressed: () => n.removeMember(m.id),
                ),
              ],
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: owner
                ? TmsChip(
                    label: context.tr('project.owner'),
                    icon: TmsIcons.crown,
                    color: DesignColor.amber,
                    compact: true,
                  )
                : RoleChip(
                    m.role,
                    mode: d.mode,
                    onChanged: (role) => n.setRole(m.id, role),
                  ),
          ),
          if (d.mode != 'Simple')
            TmsTextField(
              label: context.tr(
                'project.people.title_for',
                namedArgs: {'name': name},
              ),
              hideLabel: true,
              hint: context.tr('project.people.title_ph'),
              initialValue: m.title,
              maxLength: 80,
              fillColor: context.background,
              onChanged: (v) => n.setTitle(m.id, v),
            ),
        ],
      ),
    );
  }
}

class _Invited extends ConsumerWidget {
  const _Invited(this.email, this.role, {super.key});
  final String email, role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(newProjectProvider.select((s) => s.draft.mode));
    final n = ref.read(newProjectProvider.notifier);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        spacing: 10,
        children: [
          Icon(TmsIcons.email, color: context.muted),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  email,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                DesignLabel(context.tr('project.inv.will_ask')),
                RoleChip(
                  role,
                  mode: mode,
                  onChanged: (to) => n.setInviteRole(email, to),
                ),
              ],
            ),
          ),
          KitIconButton(
            icon: TmsIcons.close,
            tooltip: context.tr('project.people.remove'),
            onPressed: () => n.removeInvite(email),
          ),
        ],
      ),
    );
  }
}
