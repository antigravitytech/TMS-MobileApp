part of '../files_screen.dart';

/// A file's preview and details, as the web shows a picked file: the
/// picture for images, then its task, project, uploader, date and size,
/// with Open task and Download.
Future<void> _showFilePreview(
  BuildContext context,
  FileItem file, {
  required VoidCallback openTask,
}) => designSheet<void>(
  context,
  title: '',
  builder: (sheet) => _FilePreview(
    file: file,
    openTask: () {
      Navigator.pop(sheet);
      openTask();
    },
  ),
);

class _FilePreview extends StatelessWidget {
  const _FilePreview({required this.file, required this.openTask});
  final FileItem file;
  final VoidCallback openTask;

  @override
  Widget build(BuildContext context) {
    final link = Uri.tryParse(file.url);
    final picture = file.kind == FileKind.image && file.url.isNotEmpty;
    final rows = [
      (context.tr('files.task'), file.taskTitle),
      (context.tr('files.project'), file.project.isEmpty ? '—' : file.project),
      (context.tr('files.uploaded_by'), file.uploader),
      (
        context.tr('files.date'),
        DateFormat('d MMM y', context.locale.toString()).format(file.createdAt),
      ),
      (context.tr('files.size'), _size(file.size)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        if (picture)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: GestureDetector(
              onTap: link == null ? null : () => BrowserService.open(link),
              child: Image.network(
                file.url,
                height: 220,
                fit: BoxFit.cover,
                semanticLabel: file.name,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        Text(
          file.name,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        for (final (label, value) in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: DesignSpace.item,
            children: [
              SizedBox(
                width: 96,
                child: Text(label, style: TextStyle(color: context.muted)),
              ),
              Expanded(child: Text(value)),
            ],
          ),
        const SizedBox(height: DesignSpace.label),
        TmsButton(label: context.tr('files.open_task'), onPressed: openTask),
        TmsButton(
          label: context.tr('files.download'),
          outlined: true,
          trailingIcon: TmsIcons.download,
          onPressed: link == null || file.url.isEmpty
              ? null
              : () => BrowserService.open(link),
        ),
      ],
    );
  }
}
