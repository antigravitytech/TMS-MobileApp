import 'package:auto_route/auto_route.dart';

import '../../../router/tms_routes.dart';
import '../../admin/application/admin_controller.dart' show adminKindProvider;
import '../../workspace/domain/workspace_kind.dart';
import '../domain/project.dart';
import 'widgets/new_project_basics.dart';
import 'widgets/new_project_header.dart';
import 'widgets/new_project_launched.dart';
import 'widgets/new_project_people_step.dart';
import 'widgets/new_project_review.dart';
import 'widgets/new_project_ui.dart';
import 'widgets/new_project_work_step.dart';

/// Sets up a project in five steps. What's typed is kept as a draft, so
/// leaving never loses it.
class NewProjectScreen extends ConsumerStatefulWidget {
  const NewProjectScreen({super.key});

  @override
  ConsumerState<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends ConsumerState<NewProjectScreen> {
  NewProjectController get _wizard => ref.read(newProjectProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _nameSeed());
  }

  /// A template picked before the wizard opened gives the project its name
  /// and outcome.
  void _nameSeed() {
    if (!mounted) return;
    final d = ref.read(newProjectProvider).draft;
    final base = d.base;
    if (base == null || d.updatedAt.isNotEmpty) return;
    final named = namedTemplate(context, base);
    _wizard
      ..pick(named)
      ..change((d) => d.copyWith(name: named.name, outcome: named.purpose));
  }

  void _next() {
    FocusScope.of(context).unfocus();
    final issue = _wizard.next();
    if (issue == null) return;
    designToast(context, switch (issue) {
      NewProjectIssue.nameTooShort => context.tr('project.wz.name_it'),
      NewProjectIssue.badDates => context.tr('project.edit.bad_dates'),
      NewProjectIssue.pickTemplate => context.tr('project.wz.pick_template'),
      NewProjectIssue.fixPlan => templateIssueText(
        context,
        ref.read(newProjectProvider).issues.first,
      ),
    });
  }

  Future<void> _open(ProjectItem project) async {
    ref.read(openedProjectProvider.notifier).open(project.id, project.name);
    await context.router.replacePath(TmsRoute.project.path);
  }

  Future<void> _create() async {
    final plan = ref.read(newProjectProvider).draft.plan;
    try {
      await _wizard.create(plan?.name ?? '');
    } on ProjectNotPublished catch (error) {
      if (!mounted) return;
      designToast(
        context,
        context.tr(
          'project.new.not_published',
          namedArgs: {'why': projectErrorText(context, error.cause)},
        ),
      );
      await _open(error.project);
    } on Object catch (error) {
      if (mounted) projectError(context, error);
    }
  }

  Future<void> _discard() async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('project.dr.discard_title'),
      message: context.tr('project.dr.discard_body'),
      confirmLabel: context.tr('project.dr.discard'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !mounted) return;
    final left = await runProject(context, _wizard.discard);
    if (left && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newProjectProvider);
    // What was missing is being filled in, and the note covers Next.
    ref.listen(
      newProjectProvider.select((s) => s.draft),
      (_, _) => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
    );
    // Kept alive with the wizard, so the names are there on every step.
    ref.watch(newProjectPeopleProvider);
    if (state.launched case final launched?) {
      return ProjectLaunched(launched, onOpen: () => _open(launched.project));
    }
    final noun = switch (ref.watch(adminKindProvider)) {
      WorkspaceKind.family => 'plan',
      WorkspaceKind.individual => 'gig',
      _ => 'project',
    };
    final step = state.step;
    final name = state.draft.name.trim();
    return PopScope(
      canPop: !state.busy,
      onPopInvokedWithResult: (didPop, _) {
        // The list behind shows the draft just left.
        if (didPop) ref.invalidate(projectDraftsProvider);
      },
      child: DesignPage(
        key: ValueKey(step),
        title: name.isEmpty ? context.tr('projects.wizard.title_$noun') : name,
        gap: DesignSpace.section,
        actions: [NewProjectStatus(onDiscard: _discard)],
        footer: Row(
          spacing: 10,
          children: [
            if (step.index > 0)
              DesignButton(
                context.tr('common.back'),
                secondary: true,
                onPressed: state.busy ? null : _wizard.back,
              ),
            Expanded(
              child: step == ProjectStep.review
                  ? TmsButton(
                      label: context.tr('project.new.create'),
                      trailingIcon: TmsIcons.rocket,
                      busy: state.busy,
                      onPressed: state.unfinished == null ? _create : null,
                    )
                  : TmsButton(
                      label: context.tr('projects.wizard.next'),
                      trailingIcon: TmsIcons.arrowForward,
                      onPressed: _next,
                    ),
            ),
          ],
        ),
        children: [
          const NewProjectSteps(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.item,
            children: [
              DesignTitle(context.tr('project.new.title.${step.name}')),
              DesignLabel(context.tr('project.new.hint.${step.name}')),
              if (step != ProjectStep.level) const LevelSwitch(),
            ],
          ),
          switch (step) {
            ProjectStep.basics => BasicsStep(noun: noun, onNext: _next),
            ProjectStep.level => const LevelStep(),
            ProjectStep.people => const PeopleStep(),
            ProjectStep.work => const WorkStep(),
            ProjectStep.review => const ReviewStep(),
          },
        ],
      ),
    );
  }
}
