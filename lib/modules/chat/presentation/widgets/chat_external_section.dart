import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../application/chat_manage.dart';
import '../../data/chat_directory.dart';
import 'chat_widgets.dart';

/// "Outside this workspace": chats with people from other workspaces, as
/// the web lists them under the inbox. Hidden in mock mode and when empty.
class ChatExternalSection extends ConsumerWidget {
  const ChatExternalSection({super.key, required this.onOpen});
  final ValueChanged<ChatRow> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(environmentProvider).isLive) return const SizedBox.shrink();
    final rows = ref.watch(chatExternalProvider).value ?? const <ChatRow>[];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 2),
          child: Text(
            context.tr('chat.external').toUpperCase(),
            style: TextStyle(
              color: context.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
        for (final row in rows) ChatListRow(row, onTap: () => onOpen(row)),
      ],
    );
  }
}

/// The inbox's "nothing here yet" card.
class ChatEmptyCard extends StatelessWidget {
  const ChatEmptyCard({super.key});

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: DesignLabel(context.tr('chat.empty_space'), centered: true),
  );
}
