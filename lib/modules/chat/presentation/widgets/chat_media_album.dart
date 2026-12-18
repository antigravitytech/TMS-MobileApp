part of '../conversation_screen.dart';

/// Pictures and videos in a bubble, as on WhatsApp: one at its own shape,
/// two side by side, three as one over two, four or more as a grid whose
/// last cell counts the rest. [overlay] sits on the bottom-right corner.
class _MediaAlbum extends StatefulWidget {
  const _MediaAlbum({
    required this.items,
    required this.onOpen,
    required this.hero,
    this.overlay,
    this.sending = false,
  });
  final List<ChatAttachment> items;
  final ValueChanged<int> onOpen;

  /// Prefix for hero tags, unique per message.
  final String hero;
  final Widget? overlay;
  final bool sending;

  static const width = 240.0, gap = 3.0;

  @override
  State<_MediaAlbum> createState() => _MediaAlbumState();
}

class _MediaAlbumState extends State<_MediaAlbum> {
  ImageStream? stream;
  ImageStreamListener? listener;

  ChatAttachment get first => widget.items.first;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Measure a lone image so its bubble takes its shape.
    if (widget.items.length != 1 || first.kind != 'image') return;
    if (_mediaAspects.containsKey(_mediaKey(first)) || stream != null) return;
    final image = _mediaImage(context, first, width: _MediaAlbum.width);
    if (image == null) return;
    stream = image.resolve(createLocalImageConfiguration(context));
    listener = ImageStreamListener((info, _) {
      _aspect(info.image.width / info.image.height);
      _stopListening();
    }, onError: (_, _) => _stopListening());
    stream!.addListener(listener!);
  }

  void _stopListening() {
    if (listener case final l?) stream?.removeListener(l);
    listener = null;
  }

  void _aspect(double value) {
    final key = _mediaKey(first);
    if (_mediaAspects[key] == value) return;
    _mediaAspects[key] = value;
    _mediaAspects[first.name] = value;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  Widget cell(int i, double w, double h, {int more = 0}) => SizedBox(
    width: w,
    height: h,
    child: GestureDetector(
      onTap: () => widget.onOpen(i),
      child: _MaybeHero(
        tag: '${widget.hero}-$i',
        on: widget.items[i].kind == 'image',
        child: Stack(
          fit: StackFit.expand,
          children: [
            _MediaTile(
              widget.items[i],
              width: w,
              onAspect: widget.items.length == 1 ? _aspect : null,
              busy: widget.sending,
            ),
            if (more > 0)
              ColoredBox(
                color: Colors.black.withValues(alpha: .5),
                child: Center(
                  child: Text(
                    '+$more',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const w = _MediaAlbum.width, gap = _MediaAlbum.gap;
    const half = (w - gap) / 2;
    final n = widget.items.length;
    final aspect =
        (_mediaAspects[_mediaKey(first)] ?? _mediaAspects[first.name] ?? 1)
            .clamp(.75, 1.9);
    final Widget grid = switch (n) {
      1 => cell(0, w, w / aspect),
      2 => Row(
        spacing: gap,
        children: [cell(0, half, 180), cell(1, half, 180)],
      ),
      3 => Column(
        spacing: gap,
        children: [
          cell(0, w, 150),
          Row(
            spacing: gap,
            children: [cell(1, half, half), cell(2, half, half)],
          ),
        ],
      ),
      _ => Column(
        spacing: gap,
        children: [
          Row(
            spacing: gap,
            children: [cell(0, half, half), cell(1, half, half)],
          ),
          Row(
            spacing: gap,
            children: [
              cell(2, half, half),
              cell(3, half, half, more: n - 4),
            ],
          ),
        ],
      ),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          AnimatedSize(
            duration: DesignMotion.duration(context, DesignMotion.fast),
            curve: DesignMotion.curve,
            alignment: Alignment.topCenter,
            child: grid,
          ),
          if (widget.sending)
            const Positioned.fill(
              child: IgnorePointer(child: Center(child: _UploadSpinner())),
            ),
          if (widget.overlay case final overlay?)
            Positioned(right: 8, bottom: 8, child: overlay),
        ],
      ),
    );
  }
}

/// A spinner on its own dark disc, covering a video's play badge.
class _UploadSpinner extends StatelessWidget {
  const _UploadSpinner();

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 52,
    padding: const EdgeInsets.all(11),
    decoration: const BoxDecoration(
      color: Color(0xb3000000),
      shape: BoxShape.circle,
    ),
    child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
  );
}
