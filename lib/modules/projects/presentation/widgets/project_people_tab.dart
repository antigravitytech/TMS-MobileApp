import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';
import 'project_add_people.dart';
import 'project_member_sheet.dart';
import 'project_people_fields.dart';
import 'project_ui.dart';
import 'project_workload.dart';

/// Everyone on the project with their role, who was invited, who confirms
/// the work, and beyond the Simple level how full everyone's weeks are.
class ProjectPeopleTab extends ConsumerWidget {
  const ProjectPeopleTab(this.project, {super.key});
  final ProjectDetail project;

  /// The owner, then managers, then the order they joined.
  List<ProjectMember> get _members {
    final info = project.info;
    int rank(ProjectMember m) => m.userId == info.ownerId
        ? 0
        : info.roleOf(m.userId) == 'project_manager'
        ? 1
        : 2;
    final order = {for (final (i, m) in info.members.indexed) m.id: i};
    return [...info.members]..sort((a, b) {
      final by = rank(a).compareTo(rank(b));
      return by != 0 ? by : order[a.id]!.compareTo(order[b.id]!);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final members = _members;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignTitle(context.plural('project.people.title', members.length)),
        if (members.isNotEmpty)
          DesignSection(children: [for (final m in members) _MemberRow(p, m)]),
        if (p.info.invites.isNotEmpty)
          DesignSection(
            children: [for (final i in p.info.invites) _InviteRow(p, i)],
          ),
        if (p.can.invite)
          ProjectAdd(
            context.tr('project.people.add'),
            () => showAddPeople(context, p.id),
            icon: TmsIcons.addPerson,
          ),
        _Confirmers(p),
        RoleGuide(p.plan.mode),
        if (!p.plan.simple) ProjectWorkload(p),
      ],
    );
  }
}

class _MemberRow extends ConsumerWidget {
  const _MemberRow(this.project, this.member);
  final ProjectDetail project;
  final ProjectMember member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (p, m) = (project, member);
    final owner = m.userId == p.info.ownerId;
    final role = p.info.roleOf(m.userId) ?? m.projectRole;
    final mine = p.plan.tasks.where(
      (t) => t.owner == m.userId && t.state != PlanTaskState.cancelled,
    );
    final about = m.title.isEmpty ? m.detail : m.title;
    return InkWell(
      onTap: p.can.manage
          ? () => showProjectMember(context, ref, p.id, m.id)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 12,
          children: [
            PersonFace(m.name, size: 40, photo: m.photo),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    m.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  DesignLabel(
                    [
                      if (about.isNotEmpty) about,
                      context.plural(
                        'project.people.tasks',
                        mine.length,
                        namedArgs: {
                          'done':
                              '${mine.where((t) => t.state == PlanTaskState.done).length}',
                        },
                      ),
                    ].join(' · '),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      RoleChip(role, mode: p.plan.mode),
                      if (owner)
                        TmsChip(
                          label: context.tr('project.owner'),
                          icon: TmsIcons.crown,
                          color: DesignColor.amber,
                          compact: true,
                        ),
                      if (m.guest)
                        TmsChip(
                          label: context.tr('project.people.guest'),
                          color: DesignColor.teal,
                          compact: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (p.can.manage)
              Icon(TmsIcons.chevronNext, size: 18, color: context.muted),
          ],
        ),
      ),
    );
  }
}

/// Someone invited by email who hasn't answered yet.
class _InviteRow extends ConsumerWidget {
  const _InviteRow(this.project, this.invite);
  final ProjectDetail project;
  final ProjectInvite invite;

  Future<void> _resend(BuildContext context, WidgetRef ref) async {
    final text = context.tr(
      'project.people.resent',
      namedArgs: {'email': invite.email},
    );
    final copy = context.tr('project.people.copy_link');
    try {
      final link = await ref
          .read(projectTeamProvider(project.id))
          .resend(invite);
      if (!context.mounted) return;
      designToast(
        context,
        text,
        action: link.isEmpty ? null : copy,
        onAction: link.isEmpty
            ? null
            : () => Clipboard.setData(ClipboardData(text: link)),
      );
    } on Object catch (error) {
      if (context.mounted) projectError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
    child: Row(
      spacing: 10,
      children: [
        Icon(TmsIcons.email, size: 22, color: context.muted),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                invite.email,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              DesignLabel(
                context.tr(
                  'project.people.invited',
                  namedArgs: {
                    'date': projectShortDay(context, invite.expiresAt),
                  },
                ),
              ),
              RoleChip(invite.role, mode: project.plan.mode),
            ],
          ),
        ),
        if (project.can.invite) ...[
          IconButton(
            tooltip: context.tr('project.people.resend'),
            icon: const Icon(TmsIcons.send, size: 20),
            onPressed: () => _resend(context, ref),
          ),
          IconButton(
            tooltip: context.tr('project.people.cancel_invite'),
            icon: const Icon(TmsIcons.close, size: 20),
            onPressed: () => runProject(
              context,
              () => ref.read(projectTeamProvider(project.id)).cancel(invite),
              done: context.tr('project.people.cancelled'),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Who confirms the project's work. A manager can change it at any time.
class _Confirmers extends ConsumerWidget {
  const _Confirmers(this.project);
  final ProjectDetail project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final asked = p.plan.confirmers;
    final everyone = p.plan.acceptRule == 'all';
    void save(List<String> people, {required bool all}) {
      if (people.isEmpty) {
        designToast(context, context.tr('project.cf.keep_one'));
        return;
      }
      saveProject(
        context,
        ref,
        p.id,
        (e) => e.setConfirmers(people, everyone: all),
      );
    }

    return ProjectCard(
      title: context.tr('project.cf.title'),
      children: [
        if (p.can.manage && !p.plan.closed)
          ConfirmersField(
            people: {...asked, ...p.team}.toList(),
            selected: asked,
            everyone: everyone,
            mode: p.plan.mode,
            nameOf: p.nameOf,
            photoOf: p.photoOf,
            onChanged: (people) => save(people, all: everyone),
            onEveryone: (all) => save(asked, all: all),
          )
        else
          Text(asked.isEmpty ? '—' : asked.map(p.nameOf).join(', ')),
      ],
    );
  }
}
