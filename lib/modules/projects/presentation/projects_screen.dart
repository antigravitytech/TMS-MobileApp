import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../church/presentation/widgets/church_programme_ideas.dart';
import '../../individual/presentation/new_gig_screen.dart' show openNewGig;
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_vocab.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/project_detail_controller.dart';
import '../application/projects_controller.dart';
import '../domain/project.dart';

part 'widgets/project_card.dart';
part 'widgets/project_widgets.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});
  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  /// The filter chips; null is "All".
  static const filters = [null, ProjectHealth.offTrack, ProjectHealth.atRisk];

  ProjectHealth? filter;
  String? expanded;

  /// Whether this is a church's Programmes, as on the web: template cards
  /// and New programme instead of the project wizard, and no filters.
  bool get _church =>
      ref.read(activeWorkspaceKindProvider) == WorkspaceKind.church;

  /// Opens the New project wizard, or New programme in a church.
  void addProject({String? template}) => _church
      ? openNewGig(context, null, template: template)
      : TmsRoute.newProject.open(context);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectsProvider);
    final projects = async.value;
    final church =
        ref.watch(activeWorkspaceKindProvider) == WorkspaceKind.church;
    return DesignPage(
      title: workspaceWord(
        context,
        ref.watch(activeWorkspaceKindProvider),
        WorkspaceWord.projects,
        'common.projects',
      ),
      actions: [
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: DesignColor.purple,
              foregroundColor: DesignColor.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            tooltip: context.tr(
              church ? 'church.programme.title' : 'projects.new_project',
            ),
            icon: const Icon(TmsIcons.add, size: 24),
            onPressed: projects == null ? null : addProject,
          ),
        ),
      ],
      children: [
        if (projects == null && !async.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (projects == null) ...[
          DesignEmpty(
            context.tr('projects.load_failed'),
            taskErrorMessage(context, async.error),
          ),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(projectsProvider),
          ),
        ] else ...[
          if (church)
            ChurchProgrammeIdeas(
              onPick: (template) => addProject(template: template),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final (i, health) in filters.indexed)
                    _ProjectFilter(
                      label: health == null
                          ? context.tr('common.all')
                          : context.tr('projects.${health.code}'),
                      count: projects
                          .where((p) => health == null || p.health == health)
                          .length,
                      color: [
                        const Color(0xffc4bdf6),
                        DesignColor.red,
                        DesignColor.amber,
                      ][i],
                      selected: filter == health,
                      onTap: () => setState(() => filter = health),
                    ),
                ],
              ),
            ),
          if (projects.isEmpty && church) ...[
            DesignEmpty(
              context.tr('church.programme.empty_title'),
              context.tr('church.programme.empty_body'),
            ),
            DesignButton(
              context.tr('church.programme.title'),
              secondary: true,
              onPressed: addProject,
            ),
          ] else if (projects.isEmpty)
            DesignEmpty(
              context.tr('common.nothing_here'),
              context.tr('projects.empty'),
            ),
          for (final (i, project)
              in projects
                  .where((p) => filter == null || p.health == filter)
                  .indexed)
            _ProjectCard(
              key: ValueKey(project.id),
              project: project,
              // The first card starts open, as in the design.
              open: expanded == null ? i == 0 : expanded == project.id,
              onToggle: () => setState(
                () => expanded = expanded == project.id ? '' : project.id,
              ),
            ),
        ],
      ],
    );
  }
}
