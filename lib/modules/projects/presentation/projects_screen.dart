import '../../../router/tms_routes.dart';
import '../../church/presentation/widgets/church_programme_ideas.dart';
import '../../individual/presentation/new_gig_screen.dart' show openNewGig;
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_vocab.dart';
import '../application/project_drafts_controller.dart';
import '../application/project_members_controller.dart';
import '../application/projects_controller.dart';
import 'widgets/project_drafts.dart';
import 'widgets/project_invite_card.dart';
import 'widgets/project_list_card.dart';
import 'widgets/project_ui.dart';
import 'widgets/projects_filters.dart';

/// The workspace's projects, with the ones still being set up above them. A
/// church sees its programmes, with ideas to start from.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(activeWorkspaceKindProvider);
    final church = kind == WorkspaceKind.church;
    final view = ref.watch(projectListViewProvider);
    final provider = projectListProvider(view.filter);
    final list = ref.watch(provider);
    final projects = list.value;
    final shown = view.apply(projects ?? const []);
    final add = context.tr(
      church ? 'church.programme.title' : 'projects.new_project',
    );
    void start([String? template]) => church
        ? openNewGig(context, null, template: template)
        : TmsRoute.newProject.open(context);

    return DesignPage(
      title: workspaceWord(
        context,
        kind,
        WorkspaceWord.projects,
        'common.projects',
      ),
      actions: [
        KitIconButton(
          icon: TmsIcons.add,
          tooltip: add,
          primary: true,
          onPressed: start,
        ),
      ],
      children: [
        if (ref.watch(waitingInvitesProvider).isNotEmpty)
          const ProjectInvites(),
        ProjectsFilters(simple: church),
        if (church) ChurchProgrammeIdeas(onPick: start),
        if (ref.watch(projectDraftsProvider).value?.isNotEmpty ?? false)
          const ProjectDraftsStrip(),
        if (projects == null && !list.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (projects == null) ...[
          DesignEmpty(
            context.tr('projects.load_failed'),
            projectErrorText(context, list.error!),
            icon: TmsIcons.warning,
          ),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () {
              ref
                ..invalidate(provider)
                ..invalidate(projectDraftsProvider);
            },
          ),
        ] else if (shown.isEmpty && view.searching) ...[
          DesignEmpty(
            context.tr('projects.no_match'),
            '',
            icon: TmsIcons.search,
          ),
          DesignButton(
            context.tr('projects.clear_filters'),
            secondary: true,
            onPressed: ref.read(projectListViewProvider.notifier).clear,
          ),
        ] else if (shown.isEmpty) ...[
          DesignEmpty(
            context.tr(
              church
                  ? 'church.programme.empty_title'
                  : 'project.list.empty_title',
            ),
            context.tr(
              church
                  ? 'church.programme.empty_body'
                  : 'project.list.empty_body',
            ),
            icon: TmsIcons.folder,
          ),
          DesignButton(add, secondary: true, onPressed: start),
        ],
        for (final p in shown) ProjectListCard(p, key: ValueKey(p.id)),
      ],
    );
  }
}
