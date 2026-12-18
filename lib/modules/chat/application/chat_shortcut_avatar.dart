import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/widgets/tms_avatar.dart';
import '../domain/chat_models.dart';
import '../presentation/widgets/chat_widgets.dart' show chatColor;

const _size = 192;

/// A chat's avatar for the share sheet, as a base64 PNG: the person's
/// profile photo when they have one, else the chat's initials on its tint.
Future<String?> renderChatShortcutAvatar(ChatRow row) async {
  final url = TmsAvatar.photoUrl(row.photo);
  final photo = url == null ? null : await _load(url);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const full = Rect.fromLTWH(0, 0, _size * 1.0, _size * 1.0);
  canvas.drawRect(full, Paint()..color = chatColor(row.color));
  if (photo != null) {
    // Android masks the middle two thirds of an adaptive icon, so the photo
    // goes there whole. iOS crops the full square to a circle.
    final adaptive = defaultTargetPlatform == TargetPlatform.android;
    final side = adaptive ? _size * 72 / 108 : _size * 1.0;
    paintImage(
      canvas: canvas,
      rect: Rect.fromCenter(center: full.center, width: side, height: side),
      image: photo,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    );
    photo.dispose();
  } else {
    _paintInitials(canvas, row.initials);
  }
  final image = await recorder.endRecording().toImage(_size, _size);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    return png == null ? null : base64Encode(png.buffer.asUint8List());
  } finally {
    image.dispose();
  }
}

/// The tint fills the square so Android's adaptive mask and iOS's circle
/// crop both keep the initials in the middle.
void _paintInitials(Canvas canvas, String initials) {
  final text = TextPainter(
    text: TextSpan(
      text: initials.isEmpty ? '?' : initials,
      style: const TextStyle(
        color: DesignColor.ink,
        fontFamily: 'Inter',
        fontSize: _size * .3,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(
    canvas,
    Offset((_size - text.width) / 2, (_size - text.height) / 2),
  );
  text.dispose();
}

/// The photo through Flutter's image cache, or null if it can't be fetched
/// in time. The caller disposes it.
Future<ui.Image?> _load(String url) {
  final done = Completer<ui.Image?>();
  final stream = ResizeImage(
    NetworkImage(url),
    width: _size,
    height: _size,
    policy: ResizeImagePolicy.fit,
  ).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void finish(ui.Image? image) {
    stream.removeListener(listener);
    if (done.isCompleted) {
      image?.dispose();
    } else {
      done.complete(image);
    }
  }

  listener = ImageStreamListener((info, _) {
    final image = info.image.clone();
    info.dispose();
    finish(image);
  }, onError: (_, _) => finish(null));
  stream.addListener(listener);
  return done.future.timeout(
    const Duration(seconds: 10),
    onTimeout: () {
      stream.removeListener(listener);
      return null;
    },
  );
}
