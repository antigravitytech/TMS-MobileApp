import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../admin/application/admin_controller.dart';
import '../../application/chat_groups.dart';
import '../../data/chat_repository.dart';
import '../../domain/chat_models.dart';
import 'chat_group_forms.dart';
import 'chat_group_sheet.dart';
import 'chat_widgets.dart';

/// The chat groups at the top of the Groups tab: mine and the public ones
/// I can join, and "New group" for workspace managers. Hidden in mock mode.
class ChatGroupsSection extends ConsumerWidget {
  const ChatGroupsSection({super.key, required this.onOpen});

  /// Opens a channel.
  final ValueChanged<ChatRow> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(chatRepositoryProvider).groupsSupported) {
      return const SizedBox.shrink();
    }
    String t(String key) => context.tr('chat.groups.$key');
    final groups = ref.watch(chatGroupsProvider);
    final manage = ref.watch(canManageWorkspaceProvider);

    void open(ChatGroup g) =>
        showChatGroupSheet(context, groupId: g.id, onOpen: onOpen);

    Future<void> create() async {
      final draft = await showGroupForm(context);
      if (draft == null || !context.mounted) return;
      try {
        final group = await ref.read(chatGroupsProvider.notifier).create(draft);
        if (context.mounted) {
          designToast(context, t('created'));
          open(group);
        }
      } catch (error) {
        if (context.mounted) {
          designToast(context, chatErrorMessage(context, error));
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        DesignTitle(
          t('title'),
          action: manage ? t('new_group') : null,
          onTap: create,
        ),
        switch (groups) {
          AsyncValue(value: final list?) when list.isEmpty => DesignLabel(
            t(manage ? 'none_manager' : 'none'),
          ),
          AsyncValue(value: final list?) => DesignSection(
            children: [
              for (final g in list)
                DesignTile(
                  leading: ChatAvatar(
                    ChatRow(initials: g.glyph, color: g.color, name: g.name),
                    size: 40,
                    group: true,
                  ),
                  title: g.name,
                  subtitle: [
                    context.plural('chat.groups.people', g.memberCount),
                    context.plural('chat.groups.channel_count', g.channelCount),
                  ].join(' · '),
                  trailing: !g.member
                      ? KitMiniButton(t('view'), onPressed: () => open(g))
                      : g.unread > 0
                      ? KitCount(g.unread)
                      : null,
                  onTap: () => open(g),
                ),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            chatErrorMessage(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
        const SizedBox(height: 4),
      ],
    );
  }
}
