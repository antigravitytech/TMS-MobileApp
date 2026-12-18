import '../../../../router/tms_routes.dart';
import '../../domain/project.dart';
import 'project_ui.dart';

Color _color(BuildContext context, ProjectHealth h) => switch (h) {
  ProjectHealth.onTrack || ProjectHealth.complete => DesignColor.green,
  ProjectHealth.atRisk || ProjectHealth.needsUpdate => DesignColor.amber,
  ProjectHealth.offTrack => DesignColor.red,
  ProjectHealth.closed => DesignColor.teal,
  ProjectHealth.notAssessed => context.muted,
};

/// A project in the list: what it delivers, how it's doing, what's promised
/// next and how much is accepted.
class ProjectListCard extends ConsumerWidget {
  const ProjectListCard(this.project, {super.key});
  final ProjectItem project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = project;
    final next = p.milestone;
    final forecast = next?.forecast;
    final late = next != null && (forecast?.isAfter(next.due) ?? false);
    final muted = TextStyle(fontSize: 12.5, color: context.muted);
    return DesignCard(
      onTap: () {
        ref.read(openedProjectProvider.notifier).open(p.id, p.name);
        TmsRoute.project.open(context);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: CircleAvatar(
                  radius: 5,
                  backgroundColor: projectColor(p.color),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      p.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (p.outcome.isNotEmpty && p.outcome != p.name)
                      Text(
                        p.outcome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: context.muted, height: 1.35),
                      ),
                  ],
                ),
              ),
              if (p.mode case final mode?) KitTag(modeName(context, mode)),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              StateChip(
                context.tr('projects.${p.health.code}'),
                _color(context, p.health),
              ),
              if (p.reason case final why?)
                Expanded(
                  child: Text(
                    reasonText(context, why),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
            ],
          ),
          if (next == null)
            Text(context.tr('project.list.no_milestones'), style: muted)
          else
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${context.tr('project.list.next_promise')} ',
                    style: TextStyle(color: context.muted),
                  ),
                  TextSpan(
                    text: next.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: ' · ${projectDay(context, next.due)}'),
                  if (late)
                    TextSpan(
                      text: ' → ${projectShortDay(context, forecast)}',
                      style: const TextStyle(color: DesignColor.amber),
                    ),
                ],
              ),
              style: const TextStyle(fontSize: 13),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.tr('project.accepted_delivery')} ${p.accepted}%',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    context.tr(
                      'project.list.tasks_done',
                      namedArgs: {'pct': '${p.progress}%'},
                    ),
                    style: muted,
                  ),
                ],
              ),
              ProjectBar(p.accepted / 100, color: DesignColor.green),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              PersonFace(p.owner, size: 24, photo: p.ownerPhoto),
              Expanded(
                child: Text(
                  p.owner,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              ),
              if (p.draft) KitTag(context.tr('project.list.draft')),
              if (p.migrated) KitTag(context.tr('project.list.migrated')),
            ],
          ),
        ],
      ),
    );
  }
}
