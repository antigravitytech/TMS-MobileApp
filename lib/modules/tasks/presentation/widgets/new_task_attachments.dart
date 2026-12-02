part of '../task_forms.dart';

class _NewTaskAttachments extends ConsumerWidget {
  const _NewTaskAttachments({required this.draftKey, required this.enabled});

  final Object draftKey;
  final bool enabled;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    FocusScope.of(context).unfocus();
    final source = await chooseAttachmentSource(
      context,
      title: context.tr('tasks.attach_files'),
    );
    if (!context.mounted || source == null) return;
    final picked = await ref
        .read(taskDraftAttachmentsProvider(draftKey).notifier)
        .pick(source);
    if (!picked && context.mounted) {
      designToast(context, context.tr('files.the_file_picker_could_not_open'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = taskDraftAttachmentsProvider(draftKey);
    final draft = ref.watch(provider);
    final editable = enabled && !draft.picking;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Icon(TmsIcons.attachment, color: context.lavender),
          title: Text(context.tr('tasks.attach_files')),
          trailing: Icon(TmsIcons.chevronNext, size: 16, color: context.muted),
          onTap: editable ? () => _pick(context, ref) : null,
        ),
        for (final (index, file) in draft.files.indexed)
          ListTile(
            leading: Icon(TmsIcons.file, color: context.muted),
            title: Text(
              file.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
            trailing: IconButton(
              icon: const Icon(TmsIcons.close),
              tooltip: context.tr(
                'tasks.remove_attachment',
                namedArgs: {'name': file.name},
              ),
              onPressed: editable
                  ? () => ref.read(provider.notifier).remove(index)
                  : null,
            ),
          ),
      ],
    );
  }
}
