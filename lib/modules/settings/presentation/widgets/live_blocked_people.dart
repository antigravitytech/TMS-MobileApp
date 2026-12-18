part of '../blocked_people_screen.dart';

/// Settings › Blocked people from the server's block list, with unblock and
/// an undo that blocks again.
class _LiveBlockedPeople extends ConsumerWidget {
  const _LiveBlockedPeople();

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    ChatMember person,
  ) async {
    final manage = ref.read(chatManageProvider);
    try {
      await manage.unblock(person.id);
      if (!context.mounted) return;
      designToast(
        context,
        context.tr(
          'settings.blocked.unblocked',
          namedArgs: {'name': person.name},
        ),
        action: context.tr('settings.blocked.undo'),
        onAction: () => manage.block(person.id).ignore(),
      );
    } catch (error) {
      if (context.mounted) {
        designToast(context, chatErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => DesignPage(
    title: context.tr('settings.blocked.title'),
    subtitle: context.tr('settings.blocked.subtitle'),
    subtitleBelow: true,
    children: [
      _Explainer(),
      switch (ref.watch(chatBlockedProvider)) {
        AsyncValue(value: final people?) when people.isEmpty => DesignEmpty(
          context.tr('settings.blocked.none'),
          context.tr('settings.blocked.empty_body'),
          icon: TmsIcons.blocked,
        ),
        AsyncValue(value: final people?) => SettingsGroup(
          children: [
            for (final p in people)
              _PersonRow(
                key: ValueKey(p.id),
                person: BlockedPerson(
                  id: p.id,
                  name: p.name,
                  detail: p.title,
                  photo: p.photo,
                  blockedAt: DateTime.now(),
                ),
                showSince: false,
                onUnblock: () => _unblock(context, ref, p),
              ),
          ],
        ),
        AsyncValue(:final error?) => DesignLabel(
          chatErrorMessage(context, error),
        ),
        _ => const LinearProgressIndicator(),
      },
    ],
  );
}
