import 'new_project_ui.dart';

/// The project is live: what was made, and the way in.
class ProjectLaunched extends StatelessWidget {
  const ProjectLaunched(this.launched, {super.key, required this.onOpen});
  final LaunchedProject launched;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = launched;
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(DesignSpace.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: DesignSpace.field,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: DesignMotion.duration(
                      context,
                      const Duration(milliseconds: 600),
                    ),
                    curve: Curves.easeOutBack,
                    builder: (_, t, child) =>
                        Transform.scale(scale: t, child: child),
                    child: const Icon(
                      TmsIcons.rocket,
                      size: 72,
                      color: DesignColor.purple,
                    ),
                  ),
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      context.tr(
                        'project.done.title',
                        namedArgs: {'name': l.project.name},
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.5,
                      ),
                    ),
                  ),
                  Text(
                    l.invites > 0
                        ? context.plural('project.done.body_invites', l.invites)
                        : context.tr('project.done.body'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.muted, height: 1.4),
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      for (final (key, n) in [
                        ('deliverables', l.deliverables),
                        ('tasks', l.tasks),
                        ('people', l.people),
                      ])
                        Expanded(
                          child: ProjectFigure(
                            context.plural('project.done.$key', n),
                            '$n',
                          ),
                        ),
                    ],
                  ),
                  TmsButton(
                    label: context.tr('project.done.open'),
                    trailingIcon: TmsIcons.arrowForward,
                    onPressed: onOpen,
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
