part of '../notifications_screen.dart';

class _NotificationHeader extends StatelessWidget {
  const _NotificationHeader({required this.onMarkAll});

  final VoidCallback? onMarkAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
    child: Row(
      spacing: 8,
      children: [
        DesignIcon(
          icon: TmsIcons.chevronBack,
          label: context.tr('common.back'),
          onPressed: () async {
            if (!await context.router.maybePop() && context.mounted) {
              TmsRoute.home.reset(context);
            }
          },
        ),
        Expanded(
          child: Text(
            context.tr('common.notifications'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -.45,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 128),
          child: TextButton(
            onPressed: onMarkAll,
            style: TextButton.styleFrom(
              foregroundColor: context.lavender,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
            child: Text(
              context.tr('notifications.mark_all_read'),
              textAlign: TextAlign.end,
            ),
          ),
        ),
      ],
    ),
  );
}

class _NotificationTabs extends StatelessWidget {
  const _NotificationTabs({
    required this.selected,
    required this.count,
    required this.onSelect,
  });

  final NotificationFilter selected;
  final int? Function(NotificationFilter) count;
  final ValueChanged<NotificationFilter>? onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: TmsChipRow(
      children: [
        for (final tab in NotificationFilter.values)
          _NotificationFilter(
            key: ValueKey(tab),
            label: context.tr(switch (tab) {
              NotificationFilter.all => 'common.all',
              NotificationFilter.mentions => 'notifications.mentions',
              NotificationFilter.reviews => 'notifications.reviews',
              NotificationFilter.unread => 'notifications.unread',
            }),
            count: count(tab),
            selected: selected == tab,
            onTap: onSelect == null ? null : () => onSelect!(tab),
          ),
      ],
    ),
  );
}

class _NotificationFilter extends StatelessWidget {
  const _NotificationFilter({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TmsChip(
    label: label,
    selected: selected,
    onTap: onTap,
    count: count,
    compact: true,
  );
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    super.key,
    required this.item,
    required this.unread,
    required this.onTap,
  });
  final NotificationPreview item;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final appearance = switch (item.kind) {
      NotificationKind.review => _reviewAppearance,
      NotificationKind.mention => _mentionAppearance,
      NotificationKind.birthday => _birthdayAppearance,
    };
    final avatar = switch (item.initials) {
      'TB' => const Color(0xff86d6cb),
      'AE' => const Color(0xffeeabb0),
      'DM' => const Color(0xffbcd995),
      _ => DesignColor.amber,
    };
    final age = item.ageMinutes;
    final time = age == null
        ? context.tr('notifications.just_now')
        : context.plural(
            age < 60
                ? 'notifications.minutes_ago_compact'
                : 'notifications.hours_ago_compact',
            age < 60 ? age : age ~/ 60,
            name: 'count',
          );
    return _NotificationTile(
      initials: item.initials,
      avatar: avatar,
      appearance: appearance,
      message: context.tr('notifications.${item.message}'),
      time: time,
      unread: unread,
      onTap: onTap,
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.initials,
    required this.avatar,
    required this.appearance,
    this.photo,
    required this.message,
    required this.time,
    required this.unread,
    required this.onTap,
  });

  final String initials, message, time;
  final Color avatar;
  final String? photo;
  final _NotificationAppearance appearance;
  final bool unread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(18));
    return AnimatedContainer(
      duration: DesignMotion.duration(
        context,
        const Duration(milliseconds: 400),
      ),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: unread ? const Color(0x149184d9) : Colors.transparent,
        borderRadius: radius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _NotificationAvatar(
                  initials: initials,
                  color: avatar,
                  photo: photo,
                  appearance: appearance,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        message,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        time,
                        style: TextStyle(
                          color: context.muted,
                          fontSize: 12,
                          height: 1.4,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: AnimatedScale(
                    scale: unread ? 1 : 0,
                    duration: DesignMotion.duration(context, DesignMotion.page),
                    child: const CircleAvatar(
                      radius: 4.5,
                      backgroundColor: DesignColor.purple,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
