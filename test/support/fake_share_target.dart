import 'dart:async';

import 'package:sabi_pipu_tms/core/services/share_target_service.dart';

/// The share target without the platform: shares waiting and arriving, and
/// a log of the shortcut and file calls.
class FakeShareTarget extends ShareTargetService {
  FakeShareTarget({this.pending = const []}) : super(supported: true);

  List<SharePayload> pending;
  final events = StreamController<SharePayload>.broadcast();
  final calls = <String>[];
  final discarded = <String>[];

  @override
  Future<List<SharePayload>> takePending() async {
    final waiting = pending;
    pending = const [];
    return waiting;
  }

  @override
  Stream<SharePayload> get shares => events.stream;

  @override
  Future<void> publishContactShortcut({
    required String contactId,
    required String shortName,
    required String fullName,
    String? avatarUrlOrBase64,
    bool group = false,
  }) async => calls.add(
    'publish $contactId $shortName|$fullName ${avatarUrlOrBase64 ?? '-'}'
    '${group ? ' group' : ''}',
  );

  @override
  Future<void> removeContactShortcut(String contactId) async =>
      calls.add('remove $contactId');

  @override
  Future<void> removeAllContactShortcuts() async => calls.add('clear');

  @override
  Future<void> discardFiles(Iterable<SharedFile> files) async =>
      discarded.addAll([for (final file in files) file.path]);
}
