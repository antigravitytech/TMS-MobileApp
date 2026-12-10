/// A piece of a task description: text, or an inline picture.
sealed class DescriptionPart {
  const DescriptionPart();
}

class DescriptionText extends DescriptionPart {
  const DescriptionText(this.text);
  final String text;
}

class DescriptionImage extends DescriptionPart {
  const DescriptionImage(this.alt, this.url);
  final String alt;
  final Uri url;
}

final _image = RegExp(r'!\[([^\]]*)\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)');

/// Splits a markdown description into text and its `![alt](url)` pictures,
/// in order. Pictures are fetched over HTTPS: phones refuse plain HTTP, and
/// the server writes some links with `http`. Anything that isn't a web
/// link stays as text.
List<DescriptionPart> descriptionParts(String description) {
  final parts = <DescriptionPart>[];
  var at = 0;
  void text(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) parts.add(DescriptionText(trimmed));
  }

  for (final match in _image.allMatches(description)) {
    final url = Uri.tryParse(match[2]!);
    if (url == null ||
        !url.hasAuthority ||
        !url.isScheme('http') && !url.isScheme('https')) {
      continue;
    }
    text(description.substring(at, match.start));
    parts.add(
      DescriptionImage(
        match[1]!.trim(),
        url.isScheme('http') ? url.replace(scheme: 'https') : url,
      ),
    );
    at = match.end;
  }
  text(description.substring(at));
  return parts;
}
