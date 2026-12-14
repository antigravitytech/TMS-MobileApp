part of '../task_detail_screen.dart';

class _FilesPanel extends ConsumerWidget {
  const _FilesPanel(this.task);
  final TaskItem task;
  Future<void> _attach(BuildContext context, WidgetRef ref) async {
    try {
      final result = await ref
          .read(taskAttachmentProvider(task).notifier)
          .attach();
      if (context.mounted && result != TaskAttachmentOutcome.cancelled) {
        designToast(
          context,
          context.tr(
            result == TaskAttachmentOutcome.uploaded
                ? 'tasks.file_attached'
                : 'files.the_file_picker_could_not_open',
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  Future<void> _deleteFile(
    BuildContext context,
    WidgetRef ref,
    TaskFile file,
  ) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr(
        'tasks.file_delete_title',
        namedArgs: {'name': file.name},
      ),
      message: context.tr('tasks.file_delete_body'),
      confirmLabel: context.tr('tasks.file_delete'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    try {
      await ref.read(deleteTaskFileProvider)(task, file);
      if (context.mounted) {
        designToast(context, context.tr('tasks.file_deleted'));
      }
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploading = ref.watch(taskAttachmentProvider(task));
    return Column(
      spacing: 12,
      children: [
        _tabState(
          context,
          ref,
          ref.watch(taskFilesProvider(task)),
          taskFilesProvider(task),
          empty: DesignEmpty(
            context.tr('tasks.empty.files_title'),
            context.tr('tasks.empty.files_body'),
            icon: TmsIcons.file,
          ),
          (rows) => DesignSection(
            children: [
              for (final f in rows)
                DesignTile(
                  title: f.name,
                  subtitle: '${(f.size / 1024).ceil()} KB',
                  icon: TmsIcons.file,
                  trailing:
                      f.id.isNotEmpty && (f.mine || task.permissions.canEdit)
                      ? TmsIconAction(
                          icon: TmsIcons.delete,
                          tooltip: context.tr('tasks.file_delete'),
                          onTap: () => _deleteFile(context, ref, f),
                        )
                      : null,
                ),
            ],
          ),
        ),
        if (task.permissions.canUpload)
          DesignSection(
            children: [
              DesignTile(
                title: context.tr(
                  uploading ? 'tasks.attaching_file' : 'tasks.attach_a_file',
                ),
                icon: TmsIcons.add,
                onTap: uploading ? null : () => _attach(context, ref),
              ),
            ],
          ),
      ],
    );
  }
}

class _DetailsPanel extends StatelessWidget {
  const _DetailsPanel(this.task);
  final TaskItem task;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [_ChecklistSection(task), _DetailFacts(task)],
  );
}

class _DetailFacts extends StatelessWidget {
  const _DetailFacts(this.task);
  final TaskItem task;
  @override
  Widget build(BuildContext context) => DesignSection(
    children: [
      _DetailRow(context.tr('tasks.type'), taskTypeText(context, task.type)),
      if (task.project.isNotEmpty)
        _DetailRow(context.tr('common.project'), task.project),
      _DetailRow(
        context.tr('tasks.visibility'),
        context.tr(task.confidential ? 'tasks.confidential' : 'tasks.public'),
      ),
      if (task.createdAt case final created?)
        _DetailRow(context.tr('tasks.created'), _when(context, created)),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
        ),
        Text(value, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}

Future<bool?> _confirmTaskSubmission(
  BuildContext context,
  TextEditingController noteController,
  String name,
) {
  final args = {'name': name};
  String? error;
  return designSheet<bool>(
    context,
    title: context.tr('tasks.submit_for_review'),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(
            name.isEmpty
                ? 'tasks.submit_explanation_generic'
                : 'tasks.submit_explanation_named',
            namedArgs: args,
          ),
          style: TextStyle(color: context.muted),
        ),
        const SizedBox(height: 16),
        // The server needs a note, so an empty one is caught here, on the
        // field, instead of coming back as a general error.
        StatefulBuilder(
          builder: (context, refresh) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              TmsTextField(
                label: context.tr(
                  name.isEmpty
                      ? 'tasks.note_for_reviewer'
                      : 'tasks.note_for_reviewer_named',
                  namedArgs: args,
                ),
                hint: context.tr('tasks.submit_note_hint'),
                controller: noteController,
                maxLines: 3,
                errorText: error,
                onChanged: (_) {
                  if (error != null) refresh(() => error = null);
                },
              ),
              TmsButton(
                label: context.tr('tasks.submit'),
                onPressed: () {
                  if (noteController.text.trim().isEmpty) {
                    refresh(
                      () => error = context.tr('tasks.submit_note_needed'),
                    );
                    return;
                  }
                  Navigator.pop(sheet, true);
                },
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
