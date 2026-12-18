part of '../conversation_screen.dart';

/// A server conversation: the latest messages, polled while open, with
/// send and a ❤️ reaction on long press.
class _LiveThread extends ConsumerStatefulWidget {
  const _LiveThread({super.key, required this.peer});
  final ChatRow peer;
  @override
  ConsumerState<_LiveThread> createState() => _LiveThreadState();
}

class _LiveThreadState extends ConsumerState<_LiveThread> {
  static const maxFiles = 10;
  final input = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();

  /// Files to send with the next message, and people picked from `@`.
  final files = <PickedFile>[];
  final mentioned = <String, String>{};

  /// The message the next send quotes.
  ChatQuote? replying;

  @override
  void initState() {
    super.initState();
    // Text and files shared from another app wait in the composer.
    final shared = ref.read(shareDraftProvider.notifier).take(widget.peer.id);
    if (shared != null) {
      input.text = shared.text;
      files.addAll(shared.files.take(maxFiles));
      if (shared.files.length > maxFiles) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) designToast(context, context.tr('chat.max_files'));
        });
      }
    }
    input.addListener(_onInput);
  }

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  ({String trigger, String query, int start})? trigger;

  void _onInput() {
    ref
        .read(realtimeProvider)
        ?.typing(widget.peer.id, input.text.trim().isNotEmpty);
    final next = _composerTrigger(input.value);
    if (next != trigger) setState(() => trigger = next);
  }

  /// Replaces the `@`/`#` being typed with [token] and a space.
  void _complete(String token) {
    final at = trigger;
    if (at == null) return;
    final cursor = input.selection.baseOffset;
    final text = input.text.replaceRange(at.start, cursor, '$token ');
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at.start + token.length + 1),
    );
    focus.requestFocus();
  }

  /// Types [text] at the cursor, with a space before it when needed.
  void _insert(String text) {
    final value = input.value;
    final cursor = value.selection.baseOffset < 0
        ? value.text.length
        : value.selection.baseOffset;
    final before = value.text.substring(0, cursor);
    final insert = before.isEmpty || before.endsWith(' ') ? text : ' $text';
    input.value = TextEditingValue(
      text: value.text.replaceRange(cursor, cursor, insert),
      selection: TextSelection.collapsed(offset: cursor + insert.length),
    );
    focus.requestFocus();
  }

  Future<void> _attach() async {
    final title = context.tr('chat.attach_files');
    final source = await chooseAttachmentSource(context, title: title);
    if (source == null || !mounted) return;
    try {
      final picked = await MediaService.pickLocalAttachments(source);
      if (!mounted) return;
      final room = maxFiles - files.length;
      setState(() => files.addAll(picked.take(room)));
      if (picked.length > room) {
        designToast(context, context.tr('chat.max_files'));
      }
    } catch (_) {
      if (mounted) designToast(context, context.tr('chat.attach_failed'));
    }
  }

  Future<void> _record() async {
    focus.unfocus();
    final result = await ref.read(voiceRecordingProvider.notifier).start();
    if (!mounted) return;
    switch (result) {
      case VoiceStartResult.denied:
        designToast(context, context.tr('chat.mic_denied'));
      case VoiceStartResult.failed:
        designToast(context, context.tr('chat.recording_failed'));
      case VoiceStartResult.started:
        break;
    }
  }

  Future<void> _sendRecording() async {
    final file = await ref.read(voiceRecordingProvider.notifier).finish();
    if (!mounted) return;
    if (file == null || file.size == 0) {
      designToast(context, context.tr('chat.voice_note_empty'));
      return;
    }
    scrollToLatest();
    await act(
      () => ref
          .read(chatThreadProvider(widget.peer.id).notifier)
          .send(ChatOutgoing('', attachments: [file])),
    );
  }

  Future<void> _menu() async {
    final provider = chatThreadProvider(widget.peer.id);
    final action = await _showComposerMenu(context);
    if (!mounted) return;
    switch (action) {
      case _ComposerAction.meeting:
        await showBookMeetingSheet(
          context,
          day: DateTime.now(),
          conversationId: widget.peer.id,
        );
      case _ComposerAction.attach:
        await _attach();
      case _ComposerAction.task:
        _insert('#');
      case _ComposerAction.mention:
        _insert('@');
      case _ComposerAction.createTask:
        final draft = await _showChatTaskSheet(context);
        if (draft == null || !mounted) return;
        final done = context.tr('chat.task_posted');
        await act(() async {
          await ref.read(provider.notifier).createTask(draft);
          if (mounted) designToast(context, done);
          scrollToLatest();
        });
      case _ComposerAction.poll:
        final draft = await _showChatPollSheet(context);
        if (draft == null || !mounted) return;
        await act(() async {
          await ref.read(provider.notifier).createPoll(draft);
          scrollToLatest();
        });
      case null:
        break;
    }
  }

  /// The list is reversed, so the latest message is at offset 0.
  void scrollToLatest() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!scroll.hasClients || scroll.offset == 0) return;
    unawaited(
      scroll.animateTo(
        0,
        duration:
            DesignMotion.duration(context, DesignMotion.fast) == Duration.zero
            ? const Duration(milliseconds: 1)
            : DesignMotion.fast,
        curve: DesignMotion.curve,
      ),
    );
  });

  /// Quotes [message] in the composer, from a swipe or the actions menu.
  void reply(ChatMessage message) {
    setState(() => replying = message.asQuote);
    focus.requestFocus();
  }

  Future<void> act(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) designToast(context, chatErrorMessage(context, error));
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty && files.isEmpty) return;
    final message = ChatOutgoing(
      text,
      attachments: List.of(files),
      mentions: [
        for (final MapEntry(key: name, value: id) in mentioned.entries)
          if (text.contains('@$name')) id,
      ],
      replyTo: replying,
    );
    input.clear();
    setState(() {
      files.clear();
      mentioned.clear();
      replying = null;
    });
    scrollToLatest();
    await act(
      () => ref.read(chatThreadProvider(widget.peer.id).notifier).send(message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatThreadProvider(widget.peer.id);
    final thread = ref.watch(provider);
    // Follow a new message down when it's mine or I'm already near the
    // bottom; don't pull me away from older messages I'm reading.
    ref.listen(provider.select((t) => t.value?.lastOrNull), (old, next) {
      if (next == null || next.id == old?.id) return;
      final near = !scroll.hasClients || scroll.offset < 240;
      if (next.mine || near) scrollToLatest();
    });
    final typists = ref.watch(conversationTypingProvider(widget.peer.id));
    final group = widget.peer.kind != 'dm';
    final bg = context.dark ? const Color(0xff11121b) : const Color(0xffeef0f7);
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            _ConversationHeader(
              peer: widget.peer,
              status: _typingStatus(context, typists, named: group),
              call: false,
              onDetails: () => _showChatDetails(context, widget.peer),
            ),
            Expanded(
              child: switch (thread) {
                AsyncValue(value: final messages?) => _LiveMessageList(
                  messages: messages,
                  controller: scroll,
                  typists: typists,
                  named: group,
                  onRetry: (m) =>
                      act(() => ref.read(provider.notifier).retry(m)),
                  onActions: (m) => _showMessageActions(
                    context,
                    ref,
                    widget.peer.id,
                    m,
                    onReply: () => reply(m),
                    onThread: () => _showThreadSheet(context, widget.peer, m),
                  ),
                  onReply: reply,
                  onThread: (m) => _showThreadSheet(context, widget.peer, m),
                  onReact: (m, emoji) =>
                      act(() => ref.read(provider.notifier).react(m, emoji)),
                  onVote: (m, option) =>
                      act(() => ref.read(provider.notifier).vote(m, option)),
                  refreshFile: (m, file) async {
                    await ref.read(provider.notifier).refresh();
                    final fresh = ref
                        .read(provider)
                        .value
                        ?.where((x) => x.id == m.id)
                        .firstOrNull;
                    return fresh?.attachments
                        .where((a) => a.name == file.name)
                        .firstOrNull
                        ?.url;
                  },
                ),
                AsyncValue(:final error?) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      DesignLabel(chatErrorMessage(context, error)),
                      DesignButton(
                        context.tr('workspaces.try_again'),
                        secondary: true,
                        onPressed: () => ref.invalidate(provider),
                      ),
                    ],
                  ),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
            if (trigger case final t?)
              _SuggestionPanel(
                trigger: t.trigger,
                query: t.query,
                onPerson: (person) {
                  mentioned[person.name] = person.id;
                  _complete('@${person.name}');
                },
                onTask: (task) => _complete('#${task.reference}'),
              ),
            if (replying case final quote?)
              _ReplyBanner(
                quote: quote,
                onCancel: () => setState(() => replying = null),
              ),
            if (files.isNotEmpty)
              _DraftAttachments(
                files: files,
                onRemove: (file) => setState(() => files.remove(file)),
              ),
            _ConversationComposer(
              input: input,
              focus: focus,
              firstName: widget.peer.name.split(' ').first,
              send: send,
              ready: files.isNotEmpty,
              onMenu: _menu,
              recording: ref.watch(voiceRecordingProvider),
              onRecord: _record,
              onCancelRecording: () =>
                  ref.read(voiceRecordingProvider.notifier).cancel(),
              onSendRecording: _sendRecording,
            ),
          ],
        ),
      ),
    );
  }
}
