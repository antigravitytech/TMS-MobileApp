import '../../../../router/tms_routes.dart';
import '../../application/project_drafts_controller.dart';
import '../../domain/project_draft.dart';
import 'project_ui.dart';

/// Projects still being set up, shown only to the person setting them up.
/// Nothing when there are none.
class ProjectDraftsStrip extends ConsumerWidget {
  const ProjectDraftsStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(projectDraftsProvider).value ?? const [];
    if (drafts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(context.plural('project.dr.title', drafts.length)),
        for (final d in drafts) _DraftCard(d, key: ValueKey(d.id)),
      ],
    );
  }
}

class _DraftCard extends ConsumerWidget {
  const _DraftCard(this.draft, {super.key});
  final ProjectDraft draft;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('project.dr.discard_title'),
      message: context.tr('project.dr.discard_body'),
      confirmLabel: context.tr('project.dr.discard'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    await runProject(
      context,
      () => ref.read(projectDraftsProvider.notifier).remove(draft.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = draft;
    final at = DateTime.tryParse(d.updatedAt)?.toLocal();
    final name = d.name.trim().isEmpty
        ? context.tr('project.new.unnamed')
        : d.name.trim();
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              CircleAvatar(radius: 5, backgroundColor: projectColor(d.color)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    DesignLabel(
                      context.tr(
                        'project.dr.at',
                        namedArgs: {
                          'step': context.tr(
                            'project.new.step.${ProjectStep.values[d.step].name}',
                          ),
                          'when': projectDay(context, at),
                        },
                      ),
                    ),
                  ],
                ),
              ),
              StateChip(context.tr('project.list.draft'), DesignColor.amber),
            ],
          ),
          ProjectBar((d.step + 1) / ProjectStep.values.length),
          Row(
            spacing: 8,
            children: [
              KitTag(modeName(context, d.mode)),
              const Spacer(),
              KitIconButton(
                icon: TmsIcons.delete,
                tooltip: context.tr('project.dr.discard'),
                onPressed: () => _remove(context, ref),
              ),
              KitMiniButton(
                context.tr('project.dr.continue'),
                primary: true,
                onPressed: () {
                  ref.read(continuedDraftProvider.notifier).set(d);
                  TmsRoute.newProject.open(context);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
