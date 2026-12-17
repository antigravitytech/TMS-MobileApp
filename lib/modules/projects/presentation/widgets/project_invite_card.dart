import '../../../../router/tms_routes.dart';
import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';
import 'project_ui.dart';

/// Invitations waiting for my answer. Nothing when there are none.
/// [later] lets one be put off; it then shows only in the notifications.
class ProjectInvites extends ConsumerWidget {
  const ProjectInvites({
    super.key,
    this.later = true,
    this.padding = EdgeInsets.zero,
  });
  final bool later;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invites = later
        ? ref.watch(waitingInvitesProvider)
        : ref.watch(myProjectInvitesProvider).value ?? const [];
    if (invites.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          for (final i in invites)
            _InviteCard(i, key: ValueKey(i.token), later: later),
        ],
      ),
    );
  }
}

class _InviteCard extends ConsumerStatefulWidget {
  const _InviteCard(this.invite, {super.key, required this.later});
  final MyProjectInvite invite;
  final bool later;

  @override
  ConsumerState<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends ConsumerState<_InviteCard> {
  var _busy = false;

  Future<void> _answer({required bool accept}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final i = widget.invite;
    final open = ref.read(openedProjectProvider.notifier);
    // The card leaves the list with its answer, so the page speaks for it.
    final page = Navigator.of(context).context;
    final text = context.tr(
      accept ? 'project.inv.joined' : 'project.inv.declined',
      namedArgs: {'project': i.project, 'role': roleName(context, i.role)},
    );
    try {
      final joined = await ref
          .read(myProjectInvitesProvider.notifier)
          .answer(i, accept: accept);
      if (!page.mounted) return;
      designToast(page, text);
      if (joined != null) {
        open.open(joined.projectId, i.project);
        TmsRoute.project.open(page);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      projectError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.invite;
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Icon(TmsIcons.folder, color: projectColor(i.color)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      context.tr(
                        'project.inv.title',
                        namedArgs: {'project': i.project},
                      ),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    DesignLabel(
                      i.from.isEmpty
                          ? i.workspace
                          : context.tr(
                              'project.inv.from',
                              namedArgs: {
                                'name': i.from,
                                'workspace': i.workspace,
                              },
                            ),
                    ),
                  ],
                ),
              ),
              if (widget.later)
                KitIconButton(
                  icon: TmsIcons.close,
                  tooltip: context.tr('project.inv.later'),
                  onPressed: _busy
                      ? null
                      : () => ref
                            .read(laterInvitesProvider.notifier)
                            .add(i.token),
                ),
            ],
          ),
          ProjectFact(
            roleName(context, i.role),
            context.tr('project.role.${i.role}.hint'),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: DesignButton(
                  context.tr('project.inv.accept'),
                  icon: TmsIcons.check,
                  busy: _busy,
                  onPressed: () => _answer(accept: true),
                ),
              ),
              Expanded(
                child: DesignButton(
                  context.tr('project.inv.decline'),
                  secondary: true,
                  onPressed: _busy ? null : () => _answer(accept: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
