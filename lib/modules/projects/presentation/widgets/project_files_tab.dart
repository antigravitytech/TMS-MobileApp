import '../../../../router/tms_routes.dart';
import '../../../files/domain/file_item.dart';
import '../../application/project_links_controller.dart';
import 'project_evidence.dart';
import 'project_ui.dart';

/// Files kept with the plan, then the ones on its tasks.
class ProjectFilesTab extends ConsumerStatefulWidget {
  const ProjectFilesTab(this.project, {super.key});
  final ProjectDetail project;

  @override
  ConsumerState<ProjectFilesTab> createState() => _ProjectFilesTabState();
}

class _ProjectFilesTabState extends ConsumerState<ProjectFilesTab> {
  var _busy = false;

  Future<void> _upload() async {
    final done = context.tr('project.saved');
    await runProject(context, () async {
      final files = await pickProjectFiles(
        context,
        title: context.tr('project.upload'),
      );
      if (files.isEmpty || !mounted) return;
      setState(() => _busy = true);
      try {
        final project = ref.read(
          projectDetailProvider(widget.project.id).notifier,
        );
        for (final file in files) {
          await project.addFile(file);
        }
        if (mounted) designToast(context, done);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final library = ref.watch(projectLibraryProvider(p.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignTitle(context.tr('project.evidence')),
        if (p.plan.files.isEmpty)
          DesignLabel(context.tr('project.no_files'))
        else
          DesignSection(
            children: [
              for (final f in p.plan.files)
                PlanFileRow(
                  name: f.name,
                  url: f.url,
                  detail: [
                    'v${f.version}',
                    if (p.plan.deliverable(f.deliverable) case final d?)
                      context.tr(
                        'project.evidence_for',
                        namedArgs: {'name': d.name},
                      ),
                    p.firstName(f.by),
                    projectDay(context, f.day),
                  ].join(' · '),
                ),
            ],
          ),
        if (p.can.manage)
          ProjectAdd(
            context.tr(_busy ? 'project.uploading' : 'project.upload'),
            _busy ? null : _upload,
            icon: TmsIcons.upload,
          ),
        const SizedBox(height: 4),
        DesignTitle(
          context.tr('project.task_files'),
          action: context.tr('project.files.open_library'),
          onTap: () => TmsRoute.files.open(context),
        ),
        ...switch (library) {
          AsyncData(:final value) when value.isEmpty => [
            DesignLabel(context.tr('project.files.task_files_empty')),
          ],
          AsyncData(:final value) => [
            DesignSection(children: [for (final f in value) _row(f)]),
          ],
          AsyncError(:final error) => [
            DesignLabel(projectErrorText(context, error)),
            DesignButton(
              context.tr('workspaces.try_again'),
              secondary: true,
              onPressed: () => ref.invalidate(projectLibraryProvider(p.id)),
            ),
          ],
          _ => const [
            Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        },
      ],
    );
  }

  Widget _row(FileItem f) => PlanFileRow(
    name: f.name,
    url: f.url,
    detail: [
      if (f.taskTitle.isNotEmpty) f.taskTitle,
      if (f.uploader.isNotEmpty) f.uploader,
      projectDay(context, f.createdAt),
    ].join(' · '),
  );
}
