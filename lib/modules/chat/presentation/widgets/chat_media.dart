part of '../conversation_screen.dart';

/// A picture of [file]: the copy on this device while it uploads, else its
/// link, decoded at about [width] logical pixels.
ImageProvider? _mediaImage(
  BuildContext context,
  ChatAttachment file, {
  double? width,
}) {
  final ImageProvider? source = file.path != null
      ? FileImage(File(file.path!))
      : file.url != null
      ? NetworkImage(file.url!)
      : null;
  if (source == null || width == null) return source;
  final pixels = (width * MediaQuery.devicePixelRatioOf(context)).round();
  return ResizeImage(source, width: pixels, policy: ResizeImagePolicy.fit);
}

/// Width over height of pictures already measured, so a bubble keeps its
/// shape when the list rebuilds it.
final _mediaAspects = <String, double>{};

String _mediaKey(ChatAttachment file) => file.path ?? file.url ?? file.name;

/// A video's first frame, cover-fitted, with a play badge and its length.
class _VideoFrame extends StatefulWidget {
  const _VideoFrame(this.file, {this.onAspect, this.busy = false});
  final ChatAttachment file;
  final ValueChanged<double>? onAspect;

  /// Uploading: the album's spinner takes the play badge's place.
  final bool busy;

  @override
  State<_VideoFrame> createState() => _VideoFrameState();
}

class _VideoFrameState extends State<_VideoFrame> {
  late final VideoPlayerController? video = switch (widget.file) {
    ChatAttachment(:final path?) => VideoPlayerController.file(File(path)),
    ChatAttachment(:final url?) => VideoPlayerController.networkUrl(
      Uri.parse(url),
    ),
    _ => null,
  };
  bool failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final v = video;
    if (v == null) return;
    try {
      await v.initialize();
      // iOS shows black until a frame is asked for.
      await v.seekTo(Duration.zero);
      if (!mounted) return;
      final size = v.value.size;
      if (size.height > 0) widget.onAspect?.call(size.width / size.height);
      setState(() {});
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(video?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = video;
    final ready = v != null && v.value.isInitialized && !failed;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (ready)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: v.value.size.width,
              height: v.value.size.height,
              child: VideoPlayer(v),
            ),
          )
        else
          const _MediaPlaceholder(icon: TmsIcons.movie),
        if (!widget.busy)
          Center(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .45),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white54),
              ),
              child: const Icon(
                TmsIcons.playFilled,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        if (ready && v.value.duration > Duration.zero)
          Positioned(
            left: 8,
            bottom: 8,
            child: _MediaChip(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Icon(TmsIcons.movie, size: 12, color: Colors.white),
                  Text(
                    _voiceClock(v.value.duration),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A small dark pill over a picture, for a time or a video's length.
class _MediaChip extends StatelessWidget {
  const _MediaChip({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

class _MediaPlaceholder extends StatelessWidget {
  const _MediaPlaceholder({this.icon = TmsIcons.image});
  final IconData icon;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.dark ? const Color(0xff2a2b3d) : const Color(0xffdfe1ec),
    child: Center(child: Icon(icon, color: context.muted, size: 26)),
  );
}

/// One image or video, filling its box; images fade in once loaded.
class _MediaTile extends StatelessWidget {
  const _MediaTile(
    this.file, {
    required this.width,
    this.onAspect,
    this.busy = false,
  });
  final ChatAttachment file;
  final double width;
  final ValueChanged<double>? onAspect;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (file.kind == 'video') {
      return _VideoFrame(file, onAspect: onAspect, busy: busy);
    }
    final image = _mediaImage(context, file, width: width);
    if (image == null) return const _MediaPlaceholder();
    return Image(
      image: image,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      frameBuilder: (_, child, frame, synchronous) => synchronous
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: DesignMotion.duration(context, DesignMotion.fast),
              child: frame == null ? const _MediaPlaceholder() : child,
            ),
      errorBuilder: (_, _, _) =>
          const _MediaPlaceholder(icon: TmsIcons.warning),
    );
  }
}

/// A hero for pictures only: a video's flight would start a second player.
class _MaybeHero extends StatelessWidget {
  const _MaybeHero({required this.tag, required this.on, required this.child});
  final String tag;
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      on ? Hero(tag: tag, child: child) : child;
}
