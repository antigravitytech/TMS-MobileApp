import 'dart:async';
import 'dart:io';

import '../application/realtime.dart';
import '../../calendar/presentation/widgets/book_meeting_sheet.dart';
import 'dart:math' as math;

import '../../../shared/kit/kit.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/browser_service.dart';
import '../../../core/services/media_service.dart';
import '../../../shared/design/attachment_source_sheet.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../share/application/incoming_share.dart';
import '../../voice/application/voice_handoff.dart';
import '../../workspace/application/workspace_preview.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../application/chat_groups.dart';
import '../application/chat_manage.dart';
import '../../../shared/widgets/tms_avatar.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_icon_action.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../application/chat_replies.dart';
import '../application/chat_session.dart';
import '../application/chat_thread.dart';
import '../data/chat_repository.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../application/chat_voice.dart';
import '../data/chat_directory.dart';
import 'widgets/chat_group_forms.dart' show showMemberPicker;
import 'widgets/chat_widgets.dart';

part 'widgets/conversation_motion.dart';
part 'widgets/conversation_composer.dart';
part 'widgets/conversation_parts.dart';
part 'widgets/live_thread.dart';
part 'widgets/live_message.dart';
part 'widgets/live_message_list.dart';
part 'widgets/chat_composer_tools.dart';
part 'widgets/chat_message_content.dart';
part 'widgets/chat_attachments.dart';
part 'widgets/chat_media.dart';
part 'widgets/chat_media_album.dart';
part 'widgets/chat_media_viewer.dart';
part 'widgets/chat_task_sheet.dart';
part 'widgets/chat_poll_sheet.dart';
part 'widgets/message_actions.dart';
part 'widgets/chat_conversation_manage.dart';
part 'widgets/thread_sheet.dart';

class ConversationScreen extends ConsumerWidget {
  const ConversationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspace = ref.watch(environmentProvider).isLive
        ? ref.watch(activeLiveWorkspaceProvider)
        : null;
    if (ref.watch(environmentProvider).isLive) {
      final params = context.routeData.queryParams;
      final id = params.getString('conversation', '');
      final workspaceId = params.getString(
        'workspace',
        ref.watch(activeLiveWorkspaceProvider)?.id ?? '',
      );
      if (id.isNotEmpty && workspaceId.isNotEmpty) {
        final target = (id: id, workspaceId: workspaceId);
        final detail = conversationDetailProvider(target);
        return ref
            .watch(detail)
            .when(
              data: (peer) => _LiveThread(key: ValueKey(target), peer: peer),
              loading: () => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => DesignPage(
                title: context.tr('common.chat'),
                children: [
                  DesignLabel(chatErrorMessage(context, error)),
                  DesignButton(
                    context.tr('workspaces.try_again'),
                    onPressed: () => ref.invalidate(detail),
                  ),
                ],
              ),
            );
      }
    }
    if (workspace != null) {
      final peer = ref.watch(
        chatSessionProvider(workspace.id).select((s) => s.selected),
      );
      if (peer != null && peer.id.isNotEmpty) {
        return _LiveThread(key: ValueKey(peer.id), peer: peer);
      }
    }
    return ref
        .watch(chatDirectoryProvider)
        .when(
          data: (d) => _Thread(key: ValueKey(d.workspace), directory: d),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => Scaffold(
            body: Center(
              child: DesignButton(
                context.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(chatDirectoryProvider),
              ),
            ),
          ),
        );
  }
}

class _Thread extends ConsumerStatefulWidget {
  const _Thread({super.key, required this.directory});
  final ChatDirectory directory;
  @override
  ConsumerState<_Thread> createState() => _ThreadState();
}

class _ThreadState extends ConsumerState<_Thread> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final reactions = <int>{};
  bool voiceReaction = false;

  @override
  void initState() {
    super.initState();
    // "Tell Tunde I'm running late" waits in the composer for Send.
    final voice = ref
        .read(voiceHandoffProvider.notifier)
        .take(TmsRoute.conversation.name);
    if (voice?.params['text'] case final String text) input.text = text;
    // Text shared from another app; preview chats can't hold files.
    final session = ref.read(chatSessionProvider(widget.directory.workspace));
    final shared = ref
        .read(shareDraftProvider.notifier)
        .take(session.selected?.name ?? '');
    if (shared != null) input.text = shared.text;
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration:
              DesignMotion.duration(context, DesignMotion.fast) == Duration.zero
              ? const Duration(milliseconds: 1)
              : DesignMotion.fast,
          curve: DesignMotion.curve,
        );
      }
    });
  }

  void cardAction() {
    final kind = widget.directory.kind;
    if (kind == WorkspaceKind.business) {
      final preview = ref.read(workspacePreviewProvider);
      final task = preview.tasks.where((t) => t.id == 'TK-142').firstOrNull;
      if (task != null) {
        preview.selectTask(task);
        TmsRoute.task.open(context);
      }
    } else if (kind == WorkspaceKind.family) {
      WorkspaceSection.school.open(context);
    } else if (kind == WorkspaceKind.individual) {
      WorkspaceSection.gigs.open(context);
    } else {
      TmsRoute.home.open(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.directory;
    final provider = chatSessionProvider(book.workspace);
    final session = ref.watch(provider);
    final peer = session.selected ?? book.example?.peer.row;
    if (peer != null && peer.id.isNotEmpty) {
      return _LiveThread(key: ValueKey(peer.id), peer: peer);
    }
    if (peer == null) {
      return DesignPage(
        title: context.tr('common.chat'),
        children: [DesignLabel(context.tr('chat.empty_space'))],
      );
    }
    final example =
        peer.name == book.example?.peer.row.name ||
            peer.name == book.tasks.firstOrNull?.name
        ? book.example
        : null;
    final legacy =
        book.kind == WorkspaceKind.business &&
        peer.name == book.example?.peer.row.name;
    final sent = legacy
        ? ref.watch(workspacePreviewProvider.select((p) => p.messages.toList()))
        : session.messages[peer.name] ?? const <String>[];
    final typing = session.typing.contains(peer.name);
    ref.listen(provider.select((s) => s.replied.contains(peer.name)), (
      _,
      replied,
    ) {
      if (replied) scrollToLatest();
    });
    void send() {
      final value = input.text.trim();
      if (value.isEmpty) return;
      if (legacy) ref.read(workspacePreviewProvider).sendMessage(value);
      ref
          .read(provider.notifier)
          .send(peer.name, value, demoReply: example != null);
      input.clear();
      scrollToLatest();
    }

    final bg = context.dark ? const Color(0xff11121b) : const Color(0xffeef0f7);
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            _ConversationHeader(
              peer: peer,
              status: typing
                  ? context.tr('chat.typing')
                  : peer.online
                  ? context.tr('chat.online')
                  : null,
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                children: [
                  Center(child: DesignLabel(context.tr('common.today'))),
                  const SizedBox(height: 10),
                  if (example != null) ...[
                    message(example.intro, 0),
                    bubble(
                      DesignCard(
                        onTap: cardAction,
                        padding: const EdgeInsets.all(11),
                        color: context.background,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                KitStatus(
                                  context.tr(example.card[0]),
                                  DesignColor.amber,
                                ),
                                KitTag(example.card[1]),
                              ],
                            ),
                            Text(
                              example.card[2],
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            DesignLabel(example.card[3]),
                          ],
                        ),
                      ),
                    ),
                    message(example.mine, 1, mine: true),
                    bubble(_VoicePreview(duration: example.voice)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TmsChip(
                        label: '${voiceReaction ? 2 : 1}',
                        icon: TmsIcons.like,
                        selected: voiceReaction,
                        onTap: () =>
                            setState(() => voiceReaction = !voiceReaction),
                      ),
                    ),
                  ] else if (peer.preview.isNotEmpty)
                    message(peer.preview, 0),
                  for (final (i, text) in sent.indexed)
                    message(text, i + 3, mine: true),
                  if (typing)
                    bubble(const _TypingDots())
                  else if (example != null &&
                      session.replied.contains(peer.name))
                    message(example.reply, 2),
                ],
              ),
            ),
            _ConversationComposer(
              input: input,
              firstName: peer.name.split(' ').first,
              send: send,
            ),
          ],
        ),
      ),
    );
  }

  Widget message(String text, int id, {bool mine = false}) => GestureDetector(
    onLongPress: () => setState(() {
      if (!reactions.add(id)) reactions.remove(id);
    }),
    child: bubble(
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          if (reactions.contains(id)) const Icon(TmsIcons.heart, size: 14),
        ],
      ),
      mine: mine,
    ),
  );
  Widget bubble(Widget child, {bool mine = false}) =>
      _Bubble(mine: mine, child: child);
}
