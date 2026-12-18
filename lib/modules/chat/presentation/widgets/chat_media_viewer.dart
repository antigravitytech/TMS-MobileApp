part of '../conversation_screen.dart';

/// Opens a message's pictures and videos full screen at [index]: swipe
/// between them, pinch to zoom pictures, play videos, and download.
Future<void> _openMediaViewer(
  BuildContext context, {
  required List<ChatAttachment> items,
  required int index,
  required String hero,
  required String title,
  required DateTime at,
}) => Navigator.of(context, rootNavigator: true).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: DesignMotion.duration(context, DesignMotion.fast),
    reverseTransitionDuration: DesignMotion.duration(
      context,
      DesignMotion.fast,
    ),
    pageBuilder: (_, _, _) => _MediaViewer(
      items: items,
      initial: index,
      hero: hero,
      title: title,
      at: at,
    ),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

class _MediaViewer extends StatefulWidget {
  const _MediaViewer({
    required this.items,
    required this.initial,
    required this.hero,
    required this.title,
    required this.at,
  });
  final List<ChatAttachment> items;
  final int initial;
  final String hero, title;
  final DateTime at;

  @override
  State<_MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<_MediaViewer> {
  late final pages = PageController(initialPage: widget.initial);
  late int page = widget.initial;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[page];
    final link = item.downloadUrl ?? item.url;
    final locale = context.locale.toString();
    final when = DateFormat.MMMd(locale).add_Hm().format(widget.at);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: pages,
            itemCount: widget.items.length,
            onPageChanged: (i) => setState(() => page = i),
            itemBuilder: (_, i) => _MaybeHero(
              tag: '${widget.hero}-$i',
              on: widget.items[i].kind == 'image',
              child: widget.items[i].kind == 'video'
                  ? _ViewerVideo(widget.items[i])
                  : _ViewerImage(widget.items[i]),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black87, Colors.transparent],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 20),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: context.tr('common.close'),
                        color: Colors.white,
                        icon: const Icon(TmsIcons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              widget.items.length > 1
                                  ? '$when · ${context.tr('chat.media.count', namedArgs: {'index': '${page + 1}', 'total': '${widget.items.length}'})}'
                                  : when,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (link != null)
                        IconButton(
                          tooltip: context.tr('chat.media.download'),
                          color: Colors.white,
                          icon: const Icon(TmsIcons.download),
                          onPressed: () => BrowserService.open(Uri.parse(link)),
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
}

class _ViewerImage extends StatelessWidget {
  const _ViewerImage(this.file);
  final ChatAttachment file;

  @override
  Widget build(BuildContext context) {
    final image = _mediaImage(context, file);
    return InteractiveViewer(
      maxScale: 4,
      child: Center(
        child: image == null
            ? const _ViewerError()
            : Image(
                image: image,
                fit: BoxFit.contain,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const CircularProgressIndicator(color: Colors.white),
                errorBuilder: (_, _, _) => const _ViewerError(),
              ),
      ),
    );
  }
}

class _ViewerError extends StatelessWidget {
  const _ViewerError();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      const Icon(TmsIcons.warning, color: Colors.white70, size: 32),
      Text(
        context.tr('chat.media.unavailable'),
        style: const TextStyle(color: Colors.white70),
      ),
    ],
  );
}

/// A video that starts playing; tap to pause or play, drag the bar to seek.
class _ViewerVideo extends StatefulWidget {
  const _ViewerVideo(this.file);
  final ChatAttachment file;

  @override
  State<_ViewerVideo> createState() => _ViewerVideoState();
}

class _ViewerVideoState extends State<_ViewerVideo> {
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
    unawaited(_start());
  }

  Future<void> _start() async {
    final v = video;
    if (v == null) return setState(() => failed = true);
    try {
      await v.initialize();
      v.addListener(_tick);
      await v.play();
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    video?.removeListener(_tick);
    unawaited(video?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = video;
    if (failed || v == null) return const Center(child: _ViewerError());
    if (!v.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    final playing = v.value.isPlaying;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => playing ? v.pause() : v.play(),
      child: Stack(
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: v.value.aspectRatio,
              child: VideoPlayer(v),
            ),
          ),
          if (!playing)
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .45),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  TmsIcons.playFilled,
                  color: Colors.white,
                  size: 40,
                  semanticLabel: context.tr('chat.media.play'),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  spacing: 12,
                  children: [
                    Text(
                      _voiceClock(v.value.position),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    Expanded(
                      child: VideoProgressIndicator(
                        v,
                        allowScrubbing: true,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        colors: VideoProgressColors(
                          playedColor: DesignColor.purple,
                          bufferedColor: Colors.white30,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ),
                    Text(
                      _voiceClock(v.value.duration),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
