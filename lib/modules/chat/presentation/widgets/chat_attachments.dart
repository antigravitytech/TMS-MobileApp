part of '../conversation_screen.dart';

/// Files picked for the next message: pictures and videos as 120 px
/// previews, other files as named chips, each with a remove button.
class _DraftAttachments extends StatelessWidget {
  const _DraftAttachments({required this.files, required this.onRemove});
  final List<PickedFile> files;
  final ValueChanged<PickedFile> onRemove;

  static const size = 120.0;

  @override
  Widget build(BuildContext context) {
    ChatAttachment draft(PickedFile f) => ChatAttachment(
      name: f.name,
      kind: chatAttachmentKind(f.name),
      size: f.size,
      path: f.path,
    );
    final media = [
      for (final f in files)
        if (draft(f).media) f,
    ];
    final others = [
      for (final f in files)
        if (!media.contains(f)) f,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (media.isNotEmpty)
          SizedBox(
            height: size + 10,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              children: [
                for (final f in media)
                  Padding(
                    key: ValueKey(f.path),
                    padding: const EdgeInsets.only(right: 8),
                    child: DesignEntrance(
                      child: Container(
                        width: size,
                        height: size,
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.outline),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _MediaTile(draft(f), width: size),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: _RemoveButton(onTap: () => onRemove(f)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (others.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              children: [
                for (final file in others)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      avatar: Icon(
                        _fileType(file.name, draft(file).kind).icon,
                        size: 16,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(file.name, overflow: TextOverflow.ellipsis),
                      ),
                      deleteIcon: const Icon(TmsIcons.close, size: 14),
                      deleteButtonTooltipMessage: context.tr(
                        'chat.remove_file',
                      ),
                      onDeleted: () => onRemove(file),
                      backgroundColor: context.panel,
                      side: BorderSide(color: context.outline),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.tr('chat.remove_file'),
    child: Material(
      color: Colors.black.withValues(alpha: .55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(5),
          child: Icon(TmsIcons.close, size: 14, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Voice notes and other files under a message; pictures and videos are
/// in its [_MediaAlbum].
class _MessageAttachments extends StatelessWidget {
  const _MessageAttachments(this.items, {this.refresh});
  final List<ChatAttachment> items;
  final Future<String?> Function(ChatAttachment file)? refresh;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      for (final file in items)
        if (file.kind == 'audio')
          _VoiceNote(
            file,
            refresh: refresh == null ? null : () => refresh!(file),
          )
        else
          _FileCard(file),
    ],
  );
}

/// The badge text, colour and icon for a file, from its extension.
({String label, Color color, IconData icon}) _fileType(
  String name,
  String kind,
) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  final label = ext.length > 4 ? ext.substring(0, 4) : ext;
  final (color, icon) = switch (ext) {
    'pdf' => (DesignColor.red, TmsIcons.file),
    'doc' || 'docx' || 'txt' || 'rtf' => (DesignColor.blue, TmsIcons.file),
    'xls' || 'xlsx' || 'csv' => (DesignColor.green, TmsIcons.file),
    'ppt' || 'pptx' || 'key' => (DesignColor.amber, TmsIcons.file),
    'zip' || 'rar' || '7z' => (DesignColor.amber, TmsIcons.file),
    _ => switch (kind) {
      'image' => (DesignColor.teal, TmsIcons.image),
      'video' => (DesignColor.rose, TmsIcons.movie),
      _ => (DesignColor.purple, TmsIcons.file),
    },
  };
  return (label: label.toUpperCase(), color: color, icon: icon);
}

String _fileSize(BuildContext context, int bytes) {
  final number = NumberFormat('0.#', context.locale.toString());
  return switch (bytes) {
    < 1024 => context.tr('chat.file_size.b', namedArgs: {'size': '$bytes'}),
    < 1024 * 1024 => context.tr(
      'chat.file_size.kb',
      namedArgs: {'size': '${(bytes / 1024).round()}'},
    ),
    _ => context.tr(
      'chat.file_size.mb',
      namedArgs: {'size': number.format(bytes / (1024 * 1024))},
    ),
  };
}

/// A file as a card: a coloured type badge, its name over two lines, then
/// its type and size; tapping opens it.
class _FileCard extends StatelessWidget {
  const _FileCard(this.file);
  final ChatAttachment file;

  @override
  Widget build(BuildContext context) {
    final type = _fileType(file.name, file.kind);
    final link = file.downloadUrl ?? file.url;
    final details = [
      if (type.label.isNotEmpty) type.label,
      if (file.size > 0) _fileSize(context, file.size),
    ].join(' · ');
    return Semantics(
      button: link != null,
      label: context.tr('chat.media.open_file', namedArgs: {'name': file.name}),
      excludeSemantics: true,
      child: Material(
        color: Colors.black.withValues(alpha: context.dark ? .18 : .05),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: link == null
              ? null
              : () => BrowserService.open(Uri.parse(link)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Container(
                  width: 40,
                  height: 44,
                  decoration: BoxDecoration(
                    color: type.color.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: type.label.isEmpty || file.media
                      ? Icon(type.icon, size: 20, color: type.color)
                      : Text(
                          type.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .3,
                            color: type.color,
                          ),
                        ),
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      if (details.isNotEmpty)
                        Text(
                          details,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (link != null)
                  Icon(TmsIcons.download, size: 18, color: context.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
