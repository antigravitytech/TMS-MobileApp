import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file another app shared, already copied into this app's cache.
class SharedFile {
  const SharedFile({
    required this.path,
    required this.name,
    required this.mimeType,
    required this.size,
  });

  final String path, name, mimeType;
  final int size;

  static SharedFile? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = raw['path'];
    if (path is! String || path.isEmpty) return null;
    final name = raw['name'];
    return SharedFile(
      path: path,
      name: name is String && name.isNotEmpty ? name : path.split('/').last,
      mimeType: raw['mimeType'] as String? ?? 'application/octet-stream',
      size: (raw['size'] as num?)?.toInt() ?? 0,
    );
  }
}

/// What another app shared into Sabi Pipu: text and links, files, and the
/// conversation the person picked in the share sheet, if any.
class SharePayload {
  const SharePayload({
    required this.id,
    this.contactId,
    this.text = '',
    this.files = const [],
  });

  final String id;

  /// The shortcut id of the person or chat tapped in the share sheet.
  final String? contactId;
  final String text;
  final List<SharedFile> files;

  /// Nothing to send; a tapped shortcut alone still opens its chat.
  bool get hasContent => text.trim().isNotEmpty || files.isNotEmpty;

  static SharePayload? fromMap(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    final contact = raw['contactId'];
    return SharePayload(
      id: raw['id'] as String,
      contactId: contact is String && contact.isNotEmpty ? contact : null,
      text: raw['text'] as String? ?? '',
      files: [
        for (final file in raw['files'] as List? ?? const [])
          ?SharedFile.fromMap(file),
      ],
    );
  }
}

/// The native share target: content shared from other apps, and the people
/// and chats offered in the system share sheet (Android sharing shortcuts,
/// iOS `INSendMessageIntent` donations).
///
/// Every call is best effort. Where the platform code is missing, such as
/// on the web, desktop or in tests, calls do nothing.
class ShareTargetService {
  ShareTargetService({
    this._methods = const MethodChannel(methodChannelName),
    this._events = const EventChannel(eventChannelName),
    bool? supported,
  }) : _supported =
           supported ??
           (!kIsWeb &&
               (defaultTargetPlatform == TargetPlatform.android ||
                   defaultTargetPlatform == TargetPlatform.iOS));

  static const methodChannelName =
      'com.antigravitygroup.sabi_pipu_tms/share_target';
  static const eventChannelName =
      'com.antigravitygroup.sabi_pipu_tms/share_target/events';

  final MethodChannel _methods;
  final EventChannel _events;
  bool _supported;

  /// Shares waiting from before the app was ready, such as on a cold start
  /// or after the iOS share extension handed over. Each is returned once.
  Future<List<SharePayload>> takePending() async {
    final raw = await _call<List<Object?>>('takePendingShares');
    return [for (final item in raw ?? const []) ?SharePayload.fromMap(item)];
  }

  /// Shares that arrive while the app runs. Listen after [takePending]
  /// answered, so platforms without the native code never subscribe.
  Stream<SharePayload> get shares => _supported
      ? _events
            .receiveBroadcastStream()
            .map(SharePayload.fromMap)
            .where((share) => share != null)
            .cast<SharePayload>()
      : const Stream.empty();

  bool get supported => _supported;

  /// Offers a chat in the share sheet's people row and ranks it up. Call it
  /// whenever a message is sent to or received from [contactId].
  ///
  /// [avatarUrlOrBase64] is a PNG or JPEG as base64, or an https URL. The
  /// platform falls back to the app icon when it can't be read.
  Future<void> publishContactShortcut({
    required String contactId,
    required String shortName,
    required String fullName,
    String? avatarUrlOrBase64,
    bool group = false,
  }) => _call<void>('publishContactShortcut', {
    'contactId': contactId,
    'shortName': shortName,
    'fullName': fullName,
    'avatar': avatarUrlOrBase64,
    'group': group,
  });

  /// Withdraws a deleted or hidden chat from the share sheet.
  Future<void> removeContactShortcut(String contactId) =>
      _call<void>('removeContactShortcut', {'contactId': contactId});

  /// Withdraws every chat, for example on sign-out.
  Future<void> removeAllContactShortcuts() =>
      _call<void>('removeAllContactShortcuts');

  /// Deletes the cached copies of shared files that won't be sent.
  Future<void> discardFiles(Iterable<SharedFile> files) async {
    if (kIsWeb) return;
    final folders = <String>{};
    for (final file in files) {
      // Only the copies the share target made are ours to delete.
      if (!file.path.contains('/shared_content/')) continue;
      folders.add(File(file.path).parent.path);
      try {
        await File(file.path).delete();
      } on FileSystemException {
        // Already gone, or the cache was cleared.
      }
    }
    for (final folder in folders) {
      try {
        // Not recursive: a folder that still holds files stays.
        await Directory(folder).delete();
      } on FileSystemException {
        // Not empty, or already gone.
      }
    }
  }

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    if (!_supported) return null;
    try {
      return await _methods.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      _supported = false;
      return null;
    } on PlatformException {
      return null;
    }
  }
}

final shareTargetServiceProvider = Provider<ShareTargetService>(
  (ref) => ShareTargetService(),
);
