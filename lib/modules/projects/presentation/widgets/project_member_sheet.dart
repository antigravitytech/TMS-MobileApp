import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';
import 'project_form.dart';
import 'project_ui.dart';

/// One person on the project: their title and role, making them the owner
/// and removing them.
Future<void> showProjectMember(
  BuildContext context,
  WidgetRef ref,
  String projectId,
  String memberId,
) => showProjectSheet<void>(
  context,
  builder: (_) => _MemberPanel(context, projectId, memberId),
);

class _MemberPanel extends ConsumerWidget {
  const _MemberPanel(this.page, this.projectId, this.memberId);

  /// The page under the sheet, for what is said after it closes.
  final BuildContext page;
  final String projectId, memberId;

  Future<void> _setRole(
    BuildContext context,
    WidgetRef ref,
    ProjectDetail p,
    ProjectMember m,
    String role,
  ) async {
    final done = context.tr('project.saved');
    // Nobody can give themselves the manager role back, so ask first.
    final stepsDown =
        m.userId == p.me &&
        p.info.roleOf(m.userId) == 'project_manager' &&
        role != 'project_manager';
    if (stepsDown &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('project.people.demote_title'),
          message: context.tr('project.people.demote_body'),
          confirmLabel: context.tr('project.people.demote_confirm'),
          icon: TmsIcons.person,
          destructive: true,
        )) {
      return;
    }
    if (!context.mounted) return;
    await runProject(
      context,
      () => ref.read(projectTeamProvider(projectId)).setRole(m, role),
      done: done,
    );
  }

  Future<void> _makeOwner(
    BuildContext context,
    WidgetRef ref,
    ProjectMember m,
  ) async {
    final done = context.tr('project.saved');
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('project.people.owner_title'),
      message: context.tr(
        'project.people.owner_body',
        namedArgs: {'name': m.name},
      ),
      confirmLabel: context.tr('project.people.make_owner'),
      icon: TmsIcons.crown,
    );
    if (!sure || !context.mounted) return;
    await runProject(
      context,
      () => ref.read(projectTeamProvider(projectId)).makeOwner(m),
      done: done,
    );
  }

  /// Their unfinished work goes to someone else first, so nothing is left
  /// without an owner.
  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    ProjectDetail p,
    ProjectMember m,
  ) async {
    final work = unfinishedWork(p, m.userId);
    final handOver = work > 0 || p.plan.confirmers.contains(m.userId);
    final text = context.tr(
      'project.people.removed',
      namedArgs: {'name': m.name},
    );
    final others = [
      for (final id in p.team)
        if (id != m.userId) (id, p.nameOf(id)),
    ];
    final removed = await showProjectForm(
      context,
      title: context.tr(
        'project.people.remove_title',
        namedArgs: {'name': m.name},
      ),
      hint: work > 0
          ? context.plural('project.people.remove_work', work)
          : context.tr('project.people.remove_body'),
      fields: [
        if (work > 0)
          FormFieldSpec.choice(
            'to',
            context.tr('project.people.hand_to'),
            others,
            p.info.ownerId,
          ),
      ],
      button: context.tr('project.people.remove'),
      save: (v) async {
        await ref
            .read(projectTeamProvider(projectId))
            .remove(
              m,
              to: !handOver
                  ? null
                  : work > 0
                  ? v.text('to')
                  : p.info.ownerId,
            );
        return null;
      },
    );
    if (!removed) return;
    if (context.mounted) Navigator.pop(context);
    if (page.mounted) designToast(page, text);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(projectDetailProvider(projectId)).value;
    final m = p?.info.members.where((m) => m.id == memberId).firstOrNull;
    if (p == null || m == null) return const SizedBox(height: 200);
    final owner = m.userId == p.info.ownerId;
    final role = p.info.roleOf(m.userId) ?? m.projectRole;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Row(
          spacing: 12,
          children: [
            PersonFace(m.name, size: 48, photo: m.photo),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (m.detail.isNotEmpty) DesignLabel(m.detail),
                ],
              ),
            ),
          ],
        ),
        if (p.can.manage)
          SavedField(
            label: context.tr('project.people.title_optional'),
            hint: context.tr('project.people.title_ph'),
            value: m.title,
            mayBeEmpty: true,
            maxLength: 80,
            onSave: (title) => runProject(
              context,
              () => ref.read(projectTeamProvider(projectId)).setTitle(m, title),
              done: context.tr('project.saved'),
            ),
          ),
        if (p.can.manage && !owner)
          TmsDropdownField<String>(
            label: context.tr('project.people.role'),
            value: role,
            options: projectRolesFor(p.plan.mode, role),
            format: (r) => roleName(context, r),
            onChanged: (r) {
              if (r != role) _setRole(context, ref, p, m, r);
            },
          )
        else
          ProjectFact(
            context.tr('project.people.role'),
            roleName(context, role),
          ),
        DesignLabel(context.tr('project.role.$role.hint')),
        if (p.can.manage && !owner) ...[
          if (role == 'project_manager')
            DesignButton(
              context.tr('project.people.make_owner'),
              icon: TmsIcons.crown,
              secondary: true,
              onPressed: () => _makeOwner(context, ref, m),
            ),
          DesignButton(
            context.tr('project.people.remove'),
            icon: TmsIcons.removePerson,
            color: DesignColor.red,
            onPressed: () => _remove(context, ref, p, m),
          ),
        ],
      ],
    );
  }
}
