import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/media_service.dart';
import '../../files/domain/file_item.dart';

final taskDraftAttachmentsProvider = NotifierProvider.autoDispose
    .family<
      TaskDraftAttachments,
      ({List<PickedFile> files, bool picking}),
      Object
    >((_) => TaskDraftAttachments());

class TaskDraftAttachments
    extends Notifier<({List<PickedFile> files, bool picking})> {
  @override
  ({List<PickedFile> files, bool picking}) build() =>
      (files: const [], picking: false);

  /// Returns false only if the picker failed. Canceling keeps the draft intact.
  Future<bool> pick(AttachmentSource source) async {
    if (state.picking) return true;
    state = (files: state.files, picking: true);
    try {
      final picked = await MediaService.pickLocalAttachments(source);
      if (ref.mounted) {
        state = (
          files: List.unmodifiable([...state.files, ...picked]),
          picking: false,
        );
      }
      return true;
    } catch (_) {
      if (ref.mounted) state = (files: state.files, picking: false);
      return false;
    }
  }

  void remove(int index) {
    state = (
      files: List.unmodifiable([...state.files]..removeAt(index)),
      picking: state.picking,
    );
  }

  void clear() => state = (files: const [], picking: false);
}
