part of '../search_screen.dart';

/// Where each result leads. Opening a result remembers the search.
extension on _SearchScreenState {
  void _remember() => ref.read(recentSearchesProvider.notifier).add(_query);

  /// The task found is complete enough to open without another request.
  void _openTask(SearchTask hit) {
    _remember();
    ref.read(openedTaskProvider.notifier).open(hit.task);
    TmsRoute.task.open(context);
  }

  /// A live project opens on its own page; the preview's open the list.
  void _openProject(SearchProject hit) {
    _remember();
    if (!ref.read(environmentProvider).isLive || hit.project.id.isEmpty) {
      return TmsRoute.projects.open(context);
    }
    ref
        .read(openedProjectProvider.notifier)
        .open(hit.project.id, hit.project.name);
    TmsRoute.project.open(context);
  }

  /// Messages matching a settled query, from live chat only.
  List<_SearchItem> _messageHits(String settled) {
    if (settled.isEmpty || !ref.watch(environmentProvider).isLive) {
      return const [];
    }
    final day = DateFormat.MMMd(context.locale.toString());
    return [
      for (final hit
          in ref.watch(chatMessageSearchProvider(settled)).value ??
              const <ChatSearchHit>[])
        _SearchItem(
          hit.body.isEmpty ? '…' : hit.body,
          [
            hit.sender,
            hit.place,
            if (hit.at case final at?) day.format(at),
          ].where((s) => s.isNotEmpty).join(' · '),
          TmsIcons.chat,
          DesignColor.purple,
          () => _openMessage(hit),
        ),
    ];
  }

  /// Opens the conversation a message was found in.
  Future<void> _openMessage(ChatSearchHit hit) async {
    _remember();
    try {
      final inbox = await ref.read(chatDirectoryProvider.future);
      final info = await ref.read(
        chatConversationInfoProvider(hit.conversationId).future,
      );
      if (!mounted) return;
      ref.read(chatSessionProvider(inbox.workspace).notifier).open(info.row);
      TmsRoute.conversation.open(context);
    } catch (error) {
      if (mounted) designToast(context, chatErrorMessage(context, error));
    }
  }

  /// Opens a direct message; the preview's people open its reference chat.
  Future<void> _openPerson(SearchPerson person) async {
    _remember();
    if (person.id.isEmpty) return TmsRoute.conversation.open(context);
    try {
      final inbox = await ref.read(chatDirectoryProvider.future);
      final row = await ref.read(chatRepositoryProvider).start(inbox, [
        ChatContact(
          kitPerson(person.name).$1,
          'a1',
          person.name,
          person.jobTitle,
          false,
          id: person.id,
        ),
      ], group: false);
      if (!mounted) return;
      ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
      ref.invalidate(chatDirectoryProvider);
      TmsRoute.conversation.open(context);
    } catch (error) {
      if (mounted) designToast(context, chatErrorMessage(context, error));
    }
  }
}
