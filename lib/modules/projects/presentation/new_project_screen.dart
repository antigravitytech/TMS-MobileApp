import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../admin/application/admin_controller.dart' show adminKindProvider;
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/new_project_controller.dart';
import '../application/project_detail_controller.dart';
import 'widgets/new_project_customise.dart';
import 'widgets/new_project_preview.dart';
import 'widgets/new_project_steps.dart';

/// New project, as on the web: outcome, template, customise, people and
/// dates, then a preview to publish or save as a draft.
class NewProjectScreen extends ConsumerWidget {
  const NewProjectScreen({super.key});

  Future<void> _next(BuildContext context, WidgetRef ref, String noun) async {
    FocusScope.of(context).unfocus();
    final n = ref.read(newProjectProvider.notifier);
    final issue = n.next();
    if (issue == null) return;
    final draft = ref.read(newProjectProvider);
    designToast(context, switch (issue) {
      NewProjectIssue.nameTooShort => context.tr(
        'projects.wizard.name_it_$noun',
      ),
      NewProjectIssue.pickTemplate => context.tr(
        'projects.wizard.pick_template',
      ),
      NewProjectIssue.fixTemplate => templateIssueText(
        context,
        draft.issues.first,
      ),
    });
  }

  Future<void> _publish(
    BuildContext context,
    WidgetRef ref, {
    required bool draft,
  }) async {
    final state = ref.read(newProjectProvider);
    final t = state.template;
    if (t == null) return;
    try {
      final project = await ref
          .read(newProjectProvider.notifier)
          .publish(draft: draft, templateName: templateName(context, t));
      if (project == null || !context.mounted) return;
      final built = t.taskCount;
      designToast(
        context,
        draft
            ? context.tr('projects.wizard.draft_saved')
            : context.tr(
                'projects.wizard.created',
                namedArgs: {'d': '${t.deliverables.length}', 't': '$built'},
              ),
      );
      ref.read(openedProjectProvider.notifier).open(project.id, project.name);
      await context.router.replacePath(TmsRoute.project.path);
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(newProjectProvider);
    final n = ref.read(newProjectProvider.notifier);
    final kind = ref.watch(adminKindProvider);
    final noun = wizardNoun(kind);
    final last = draft.step == NewProjectStep.preview;
    final dirty = draft.name.trim().isNotEmpty || draft.base != null;
    return PopScope(
      canPop: !dirty || draft.busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leave = await showTmsConfirmDialog(
          context,
          title: context.tr('projects.wizard.discard_title_$noun'),
          message: context.tr('projects.wizard.discard_body'),
          confirmLabel: context.tr('projects.wizard.discard'),
          icon: TmsIcons.delete,
          destructive: true,
        );
        if (leave) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: context.background,
        // Below the page, so toasts float above the actions.
        bottomNavigationBar: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.outline)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
              child: Row(
                children: [
                  if (draft.step.index > 0)
                    TextButton(
                      onPressed: draft.busy ? null : n.back,
                      child: Text(context.tr('projects.wizard.back')),
                    ),
                  TextButton(
                    onPressed: draft.canPublish
                        ? () => _publish(context, ref, draft: true)
                        : null,
                    child: Text(context.tr('projects.wizard.save_draft')),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: DesignButton(
                      context.tr(
                        last
                            ? 'projects.wizard.publish'
                            : 'projects.wizard.next',
                      ),
                      busy: draft.busy,
                      icon: last ? TmsIcons.check : TmsIcons.arrowForward,
                      onPressed: last
                          ? (draft.canPublish
                                ? () => _publish(context, ref, draft: false)
                                : null)
                          : () => _next(context, ref, noun),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: Row(
                      spacing: 10,
                      children: [
                        DesignIcon(
                          icon: TmsIcons.close,
                          label: context.tr('projects.wizard.close'),
                          onPressed: () => context.router.maybePop(),
                        ),
                        Expanded(
                          child: Text(
                            context.tr('projects.wizard.title_$noun'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StepBar(step: draft.step, onTap: n.goTo),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: DesignMotion.duration(
                        context,
                        DesignMotion.fast,
                      ),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(.04, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: ListView(
                        key: ValueKey(draft.step),
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        children: [
                          switch (draft.step) {
                            NewProjectStep.outcome => OutcomeStep(noun: noun),
                            NewProjectStep.template => TemplateStep(kind: kind),
                            NewProjectStep.customise => const CustomiseStep(),
                            NewProjectStep.people => const PeopleStep(),
                            NewProjectStep.preview => const PreviewStep(),
                          },
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Five segments that fill as the steps are done; a done step can be
/// tapped to go back to it.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.onTap});
  final NewProjectStep step;
  final ValueChanged<NewProjectStep> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
    child: Row(
      spacing: 6,
      children: [
        for (final s in NewProjectStep.values)
          Expanded(
            child: Semantics(
              button: s.index < step.index,
              selected: s == step,
              child: InkWell(
                onTap: s.index < step.index ? () => onTap(s) : null,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: Stack(
                          children: [
                            Container(height: 4, color: context.raised),
                            AnimatedFractionallySizedBox(
                              duration: DesignMotion.duration(
                                context,
                                DesignMotion.page,
                              ),
                              curve: DesignMotion.curve,
                              widthFactor: s.index <= step.index ? 1 : 0,
                              child: Container(
                                height: 4,
                                color: DesignColor.purple,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        context.tr('projects.wizard.steps.${s.name}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: s == step
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: s == step ? context.foreground : context.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
