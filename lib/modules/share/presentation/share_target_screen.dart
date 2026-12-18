import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/share_target_service.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_search_field.dart';
import '../../chat/application/chat_directory.dart';
import '../../chat/application/chat_session.dart';
import '../../chat/presentation/widgets/chat_widgets.dart';
import '../application/incoming_share.dart';
import '../application/share_flow.dart';
import 'share_target_listener.dart';

/// "Send to": what another app shared, and the chats it can go to.
/// Picking one opens it with the share in the composer; leaving drops it.
class ShareTargetScreen extends ConsumerStatefulWidget {
  const ShareTargetScreen({super.key});

  @override
  ConsumerState<ShareTargetScreen> createState() => _ShareTargetScreenState();
}

class _ShareTargetScreenState extends ConsumerState<ShareTargetScreen> {
  var _query = '';

  void _choose(ChatDirectory inbox, ChatRow row, SharePayload share) {
    final flow = ref.read(shareFlowProvider);
    if (row.id.isNotEmpty) {
      flow.deliver(share, row.id);
      unawaited(
        context.router.replacePath(
          shareConversationPath(inbox.workspace, row.id),
        ),
      );
      return;
    }
    // Local preview chats keep text only.
    if (share.files.isNotEmpty) {
      designToast(context, context.tr('share.preview_text_only'));
      unawaited(ref.read(shareTargetServiceProvider).discardFiles(share.files));
    }
    ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
    flow.deliver(share, row.name);
    unawaited(context.router.replacePath(TmsRoute.conversation.path));
  }

  @override
  Widget build(BuildContext context) {
    final share = ref.watch(incomingShareProvider);
    final title = context.tr('share.title');
    if (share == null) {
      return DesignPage(
        title: title,
        children: [
          DesignEmpty(
            context.tr('share.nothing_title'),
            context.tr('share.nothing_body'),
            icon: TmsIcons.share,
          ),
        ],
      );
    }
    final inbox = ref.watch(chatDirectoryProvider);
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (!popped) return;
        unawaited(ref.read(incomingShareProvider.notifier).discard());
      },
      child: DesignPage(
        title: title,
        children: [
          _SharePreview(share),
          TmsSearchField(
            hint: context.tr('share.search_chats'),
            onChanged: (value) => setState(() => _query = value),
          ),
          ...switch (inbox) {
            AsyncValue(value: final book?) => _rows(book, share),
            AsyncValue(error: final error?) => [
              DesignLabel(chatErrorMessage(context, error)),
              DesignButton(
                context.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(chatDirectoryProvider),
              ),
            ],
            _ => const [Center(child: CircularProgressIndicator())],
          },
        ],
      ),
    );
  }

  List<Widget> _rows(ChatDirectory book, SharePayload share) {
    final query = _query.trim().toLowerCase();
    final session = ref.watch(chatSessionProvider(book.workspace));
    final rows = [
      ?book.pinned,
      ...session.contacts,
      ...book.recent,
      ...session.groups,
      ...book.groups,
      ...book.tasks,
    ].where((row) => !row.blockedByMe).toList();
    final seen = <String>{};
    final matches = [
      for (final row in rows)
        if ((query.isEmpty || row.name.toLowerCase().contains(query)) &&
            seen.add(row.id.isEmpty ? row.name : row.id))
          row,
    ];
    if (matches.isEmpty) {
      return [
        DesignEmpty(
          context.tr(
            query.isEmpty ? 'share.no_chats_title' : 'share.no_matches',
          ),
          context.tr(
            query.isEmpty ? 'share.no_chats_body' : 'share.no_matches_body',
          ),
          icon: TmsIcons.comment,
        ),
      ];
    }
    return [
      DesignLabel(context.tr('share.chats')),
      for (final row in matches)
        ChatListRow(
          row,
          group: row.kind == 'group' || row.kind == 'channel',
          onTap: () => _choose(book, row, share),
        ),
    ];
  }
}

/// The shared text and files, as they'll go into the composer.
class _SharePreview extends StatelessWidget {
  const _SharePreview(this.share);
  final SharePayload share;

  static IconData _icon(SharedFile file) => switch (file.mimeType) {
    final type when type.startsWith('image/') => TmsIcons.image,
    final type when type.startsWith('video/') => TmsIcons.movie,
    final type when type.startsWith('audio/') => TmsIcons.music,
    _ => TmsIcons.file,
  };

  @override
  Widget build(BuildContext context) {
    final text = share.text.trim();
    return DesignCard(
      padding: const EdgeInsets.all(DesignSpace.field),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: DesignSpace.label,
        children: [
          DesignLabel(
            share.files.isEmpty
                ? context.tr('share.sharing_text')
                : context.plural('share.sharing_files', share.files.length),
          ),
          if (text.isNotEmpty)
            Text(text, maxLines: 4, overflow: TextOverflow.ellipsis),
          if (share.files.isNotEmpty)
            Wrap(
              spacing: DesignSpace.label,
              runSpacing: DesignSpace.label,
              children: [
                for (final file in share.files)
                  TmsChip(label: file.name, icon: _icon(file), compact: true),
              ],
            ),
        ],
      ),
    );
  }
}
