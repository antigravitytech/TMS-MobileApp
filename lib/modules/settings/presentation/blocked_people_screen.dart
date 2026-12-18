import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_avatar.dart';
import '../../chat/application/chat_manage.dart';
import '../../chat/domain/chat_content.dart' show ChatMember;
import '../../chat/presentation/widgets/chat_widgets.dart'
    show chatErrorMessage;
import '../application/device_settings_controller.dart';
import '../domain/blocked_person.dart';
import 'widgets/settings_ui.dart';

part 'widgets/live_blocked_people.dart';

/// Settings › Blocked people: who can't message me, and a way to undo it.
class BlockedPeopleScreen extends ConsumerWidget {
  const BlockedPeopleScreen({super.key});

  Future<void> _unblock(
    BuildContext context,
    BlockedPeopleNotifier notifier,
    BlockedPerson person,
  ) async {
    final removed = await notifier.unblock(person.id);
    if (removed == null || !context.mounted) return;
    designToast(
      context,
      context.tr(
        'settings.blocked.unblocked',
        namedArgs: {'name': person.name},
      ),
      action: context.tr('settings.blocked.undo'),
      onAction: () => notifier.restore(removed.$1, removed.$2),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(environmentProvider).isLive) {
      return const _LiveBlockedPeople();
    }
    final people = ref.watch(blockedPeopleProvider);
    final notifier = ref.read(blockedPeopleProvider.notifier);
    return DesignPage(
      title: context.tr('settings.blocked.title'),
      subtitle: context.tr('settings.blocked.subtitle'),
      subtitleBelow: true,
      children: [
        _Explainer(),
        AnimatedSwitcher(
          duration: DesignMotion.duration(context, DesignMotion.page),
          child: people.isEmpty
              ? DesignEmpty(
                  context.tr('settings.blocked.none'),
                  context.tr('settings.blocked.empty_body'),
                  icon: TmsIcons.blocked,
                )
              : SettingsGroup(
                  key: const ValueKey('list'),
                  children: [
                    for (final person in people)
                      _PersonRow(
                        key: ValueKey(person.id),
                        person: person,
                        onUnblock: () => _unblock(context, notifier, person),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// What blocking does and doesn't do, from the web app's block dialog.
class _Explainer extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: DesignColor.rose.withValues(alpha: .08),
      border: Border.all(color: DesignColor.rose.withValues(alpha: .2)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const SettingsIcon(TmsIcons.blocked, DesignColor.rose, size: 36),
        Expanded(
          child: Text(
            context.tr('settings.blocked.hint'),
            style: TextStyle(color: context.muted, fontSize: 13, height: 1.45),
          ),
        ),
      ],
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    super.key,
    required this.person,
    required this.onUnblock,
    this.showSince = true,
  });
  final BlockedPerson person;
  final VoidCallback onUnblock;

  /// The server doesn't say when someone was blocked.
  final bool showSince;

  @override
  Widget build(BuildContext context) {
    final since = context.tr(
      'settings.blocked.since',
      namedArgs: {
        'date': DateFormat.MMMd(
          context.locale.toString(),
        ).format(person.blockedAt),
      },
    );
    return SettingsRow(
      title: person.name,
      detail: [
        person.detail,
        if (showSince) since,
      ].where((s) => s.isNotEmpty).join(' · '),
      leading: TmsAvatar(
        name: person.name,
        initials: person.initials,
        photo: person.photo,
        color: const Color(0xffc9cbe0),
      ),
      trailing: OutlinedButton(
        onPressed: onUnblock,
        style: OutlinedButton.styleFrom(
          foregroundColor: context.lavender,
          side: BorderSide(color: DesignColor.purple.withValues(alpha: .5)),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          context.tr('settings.blocked.unblock'),
          semanticsLabel: context.tr(
            'settings.blocked.unblock_name',
            namedArgs: {'name': person.name},
          ),
        ),
      ),
    );
  }
}
