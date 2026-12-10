part of '../task_detail_screen.dart';

/// A task's description with its pasted pictures shown, not their
/// markdown. Tapping a picture opens it full size.
class _Description extends StatelessWidget {
  const _Description(this.markdown);
  final String markdown;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: context.muted, fontSize: 15, height: 1.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final part in descriptionParts(markdown))
          switch (part) {
            DescriptionText(:final text) => SelectableText(text, style: style),
            DescriptionImage(:final alt, :final url) => Semantics(
              image: true,
              label: alt,
              button: true,
              child: GestureDetector(
                onTap: () => BrowserService.open(url),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: Image.network(
                      url.toString(),
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                      loadingBuilder: (context, child, progress) =>
                          progress == null
                          ? child
                          : const SizedBox(
                              height: 120,
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                      errorBuilder: (_, _, _) => Text(
                        alt.isEmpty ? url.toString() : alt,
                        style: style.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          },
      ],
    );
  }
}
