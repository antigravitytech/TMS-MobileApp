import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/tms_icons.dart';
import '../kit/kit.dart';

/// A person's avatar: their profile photo when they have one, otherwise
/// the initials of their name, otherwise a person glyph.
///
/// Use it for people only. Workspaces, groups and other glyphs keep
/// `DesignAvatar` or their own badge.
class TmsAvatar extends StatelessWidget {
  const TmsAvatar({
    super.key,
    this.name,
    this.photo,
    this.bytes,
    this.initials,
    this.color,
    this.size = 40,
    this.ring = false,
  });

  /// The person's name, for initials and a stable fill colour.
  final String? name;

  /// The profile photo's address. Only `https` addresses load; anything else
  /// shows the initials.
  final String? photo;

  /// A photo already in memory, such as one just picked. Wins over [photo].
  final Uint8List? bytes;

  /// Initials to show instead of ones taken from [name].
  final String? initials;

  /// Fill behind the initials; defaults to a colour picked from [name].
  final Color? color;
  final double size;

  /// A purple ring, as on the profile page.
  final bool ring;

  /// The photo as an image, or null when there's none to load.
  static ImageProvider? imageOf({String? photo, Uint8List? bytes}) {
    if (bytes != null && bytes.isNotEmpty) return MemoryImage(bytes);
    final url = photoUrl(photo);
    return url == null ? null : NetworkImage(url);
  }

  /// [photo] when it's an `https` address with a host, else null.
  static String? photoUrl(String? photo) {
    final uri = Uri.tryParse(photo?.trim() ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri.toString();
  }

  @override
  Widget build(BuildContext context) {
    final label = name?.trim() ?? '';
    final face = label.isEmpty ? null : kitPerson(label);
    final given = initials?.trim() ?? '';
    final letters = given.isNotEmpty ? given : _initialsOf(label, face?.$1);
    final fill =
        color ??
        (letters.isEmpty ? KitColor.avatar(8) : face?.$2 ?? KitColor.avatar(1));
    final image = imageOf(photo: photo, bytes: bytes);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final fallback = _Face(letters: letters, fill: fill, size: size);
    Widget avatar = SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: image == null
            ? fallback
            : Image(
                image: ResizeImage.resizeIfNeeded(
                  (size * dpr).round(),
                  null,
                  image,
                ),
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                // The initials show while the photo loads, and stay if it
                // can't be fetched or has expired.
                frameBuilder: (_, child, frame, sync) =>
                    sync || frame != null ? child : fallback,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
    if (ring) {
      avatar = Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: DesignColor.purple, width: 2),
        ),
        child: avatar,
      );
    }
    // The name sits beside the avatar, so screen readers skip the picture.
    return ExcludeSemantics(child: avatar);
  }
}

/// The first letters of a full name's first two words. A first name alone,
/// as the preview's sample people use, keeps the prototype's initials.
String _initialsOf(String name, String? sample) {
  final words = name
      .split(RegExp(r'\s+'))
      .where((w) => RegExp(r'^\p{L}', unicode: true).hasMatch(w))
      .toList();
  if (words.length < 2) return sample == null || sample == '?' ? '' : sample;
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

class _Face extends StatelessWidget {
  const _Face({required this.letters, required this.fill, required this.size});
  final String letters;
  final Color fill;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    color: fill,
    child: letters.isEmpty
        ? Icon(TmsIcons.person, size: size * .5, color: DesignColor.ink)
        : Text(
            letters,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              color: DesignColor.ink,
              fontWeight: FontWeight.w800,
              fontSize: size * .32,
              height: 1,
            ),
          ),
  );
}
