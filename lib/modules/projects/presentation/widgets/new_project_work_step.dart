import '../../../admin/application/admin_controller.dart'
    show adminKindProvider;
import '../../application/project_templates_controller.dart';
import 'new_project_planner.dart';
import 'new_project_template_card.dart';
import 'new_project_ui.dart';
import 'project_form.dart';

/// The work: a list, a template or nothing to start from, then the plan.
class WorkStep extends ConsumerWidget {
  const WorkStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    if (d.plan == null) return const _Start();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        const _Origin(),
        const WorkPlanner(),
        if (d.invites.isNotEmpty)
          DesignLabel(context.tr('project.new.guests_later')),
      ],
    );
  }
}

/// Where the work plan starts.
class _Start extends ConsumerStatefulWidget {
  const _Start();

  @override
  ConsumerState<_Start> createState() => _StartState();
}

class _StartState extends ConsumerState<_Start> {
  var _list = false;

  Future<void> _delete(ProjectTemplate t) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('project.te.delete_title'),
      message: t.name,
      confirmLabel: context.tr('project.te.delete'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !mounted) return;
    await runProject(
      context,
      () => ref.read(projectTemplatesProvider.notifier).remove(t),
      done: context.tr('project.te.deleted'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = ref.read(newProjectProvider.notifier);
    final mine = ref.watch(projectTemplatesProvider);
    final own = mine.value ?? const <ProjectTemplate>[];
    Widget card(ProjectTemplate t, int tone, {VoidCallback? onDelete}) =>
        TemplateCard(
          template: t,
          tone: tone,
          selected: false,
          onDelete: onDelete,
          onTap: () => n.pick(namedTemplate(context, t)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignSection(
          children: [
            DesignTile(
              title: context.tr('project.wp.list'),
              subtitle: context.tr('project.wp.list_body'),
              icon: TmsIcons.importList,
              color: DesignColor.teal,
              onTap: () => setState(() => _list = !_list),
            ),
          ],
        ),
        if (_list)
          WorkListBox(
            action: context.tr('project.wp.make'),
            onDone: n.startFromList,
          ),
        DesignTitle(context.tr('project.wz.built_in')),
        card(blankTemplate, 0),
        for (final (i, t) in templatesFor(ref.watch(adminKindProvider)).indexed)
          card(t, i + 1),
        if (own.isNotEmpty) DesignTitle(context.tr('project.wz.mine')),
        for (final (i, t) in own.indexed)
          card(t, i, onDelete: () => _delete(t)),
        if (mine.hasError)
          ProjectNote(
            context.tr('project.te.load_failed'),
            actions: [
              KitMiniButton(
                context.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(projectTemplatesProvider),
              ),
            ],
          ),
      ],
    );
  }
}

/// What the plan was made from, saving it as a template and starting over.
class _Origin extends ConsumerWidget {
  const _Origin();

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    ProjectTemplate? own,
  ) async {
    final state = ref.read(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final templates = ref.read(projectTemplatesProvider.notifier);
    final plan = state.draft.plan!.copyWith(mode: state.draft.mode);
    if (state.issues.firstOrNull case final issue?) {
      designToast(context, templateIssueText(context, issue));
      return;
    }
    if (own != null) {
      await runProject(
        context,
        () async => n.keptAs(await templates.replace(own, plan)),
        done: context.tr('project.te.updated', namedArgs: {'name': own.name}),
      );
      return;
    }
    var name = '';
    final saved = await showProjectForm(
      context,
      title: context.tr('project.te.save_title'),
      fields: [
        FormFieldSpec.text(
          'name',
          context.tr('project.te.name'),
          required: true,
          initial: plan.name.trim().isEmpty ? state.draft.name : plan.name,
        ),
      ],
      button: context.tr('project.save'),
      save: (v) async {
        name = v.text('name');
        n.keptAs(await templates.create(plan, name));
        return null;
      },
    );
    if (saved && context.mounted) {
      designToast(
        context,
        context.tr('project.te.saved', namedArgs: {'name': name}),
      );
    }
  }

  Future<void> _restart(BuildContext context, WidgetRef ref) async {
    final state = ref.read(newProjectProvider);
    final base = state.draft.base;
    final untouched = base != null && !base.blank && !state.modified;
    if (!untouched &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('project.new.change_title'),
          message: context.tr('project.new.change_body'),
          confirmLabel: context.tr('project.new.change_template'),
          icon: TmsIcons.undo,
        )) {
      return;
    }
    ref.read(newProjectProvider.notifier).pick(null);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final plan = d.plan!;
    final own = !plan.custom
        ? null
        : (ref.watch(projectTemplatesProvider).value ?? const [])
              .where((t) => t.id == plan.id)
              .firstOrNull;
    return ProjectCard(
      children: [
        Text(
          d.base == null || d.base!.blank
              ? context.tr('project.wp.own')
              : context.tr('project.new.from', namedArgs: {'name': plan.name}),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            KitMiniButton(
              context.tr(own == null ? 'project.te.save' : 'project.te.update'),
              onPressed: () => _save(context, ref, own),
            ),
            KitMiniButton(
              context.tr('project.new.change_template'),
              onPressed: () => _restart(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}
