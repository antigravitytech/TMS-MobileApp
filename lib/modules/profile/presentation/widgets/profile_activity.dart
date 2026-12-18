part of '../profile_screen.dart';

class _ProfileCaption extends StatelessWidget {
  const _ProfileCaption(this.text, {this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      height: 1.4,
      color: color ?? context.muted,
      letterSpacing: 0,
    ),
  );
}

class _ProfileRelation extends StatelessWidget {
  const _ProfileRelation({
    required this.avatar,
    required this.title,
    required this.detail,
    required this.route,
    this.captionFirst = false,
    this.beforeOpen,
  });
  final Widget avatar;
  final String title, detail;
  final TmsRoute route;
  final VoidCallback? beforeOpen;
  final bool captionFirst;
  @override
  Widget build(BuildContext context) {
    final heading = Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
    final caption = _ProfileCaption(detail);
    return InkWell(
      onTap: () {
        beforeOpen?.call();
        route.open(context);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            avatar,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (captionFirst) ...[
                    caption,
                    heading,
                  ] else ...[
                    heading,
                    if (detail.isNotEmpty) caption,
                  ],
                ],
              ),
            ),
            Icon(TmsIcons.chevronNext, size: 15, color: context.muted),
          ],
        ),
      ),
    );
  }
}

class _ReportAvatars extends StatelessWidget {
  const _ReportAvatars(this.people);
  final List<ProfilePerson> people;
  static const _colors = [
    Color(0xff86d6cb),
    Color(0xffeeabb0),
    Color(0xffbcd995),
    DesignColor.amber,
  ];
  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return CircleAvatar(
        radius: 18,
        backgroundColor: context.raised,
        foregroundColor: context.muted,
        child: const Icon(TmsIcons.people, size: 18),
      );
    }
    return SizedBox(
      width: 86,
      height: 28,
      child: Stack(
        children: [
          for (final (index, person) in people.take(4).indexed)
            PositionedDirectional(
              start: 19.0 * index,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.panel,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(1.5),
                  child: TmsAvatar(
                    name: person.name,
                    initials: _initials(person.name),
                    photo: person.photo,
                    size: 25,
                    color: _colors[index],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StreakHistory extends ConsumerWidget {
  const _StreakHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(profileStreakHistoryProvider);
    final days = history.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: DesignTitle(context.tr('profile.streak_history'))),
            if (days != null)
              _ProfileCaption(
                context.tr(
                  days.length == 105
                      ? 'profile.last_15_weeks'
                      : 'profile.last_90_days',
                ),
              ),
          ],
        ),
        if (days != null)
          _StreakGrid(days)
        else if (history.hasError)
          DesignCard(
            child: Column(
              spacing: 8,
              children: [
                DesignLabel(context.tr('profile.streak_history_unavailable')),
                TextButton(
                  onPressed: () => ref.invalidate(profileStreakHistoryProvider),
                  child: Text(context.tr('workspaces.try_again')),
                ),
              ],
            ),
          )
        else
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _StreakGrid extends StatelessWidget {
  const _StreakGrid(this.days);

  final List<StreakDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = [
      context.raised,
      const Color(0xff9184d9).withValues(alpha: .35),
      const Color(0xff9184d9).withValues(alpha: .65),
      DesignColor.purple,
    ];
    final columns = (days.length + 6) ~/ 7;
    final padding = columns * 7 - days.length;
    final date = DateFormat.yMMMd(context.locale.toString());
    final number = NumberFormat.decimalPattern(context.locale.toString());

    Widget cell(int index) {
      if (index < 0) {
        return const Expanded(child: AspectRatio(aspectRatio: 1));
      }
      final day = days[index];
      return Expanded(
        child: Tooltip(
          message: context.plural(
            'profile.streak_day_approvals',
            day.count,
            namedArgs: {
              'date': date.format(day.date),
              'count': number.format(day.count),
            },
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors[day.count.clamp(0, 3)],
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      );
    }

    return DesignCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 10,
        children: [
          Semantics(
            label: context.tr('profile.activity_description'),
            child: Column(
              spacing: 4,
              children: [
                for (var row = 0; row < 7; row++)
                  Row(
                    spacing: 4,
                    children: [
                      for (var col = 0; col < columns; col++)
                        cell(col * 7 + row - padding),
                    ],
                  ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 5,
            children: [
              _ProfileCaption(context.tr('profile.less')),
              for (final color in colors)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              _ProfileCaption(context.tr('common.more')),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid(this.earned);
  final Set<Badge> earned;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (badge, key, icon, color) in const [
          (Badge.firstTime, 'first_time', TmsIcons.check, DesignColor.green),
          (Badge.weekStreak, 'week_streak', TmsIcons.flame, Color(0xfff29962)),
          (Badge.early, 'early', TmsIcons.clock, DesignColor.amber),
          (
            Badge.zeroOverdue,
            'zero_overdue',
            TmsIcons.clock,
            DesignColor.purple,
          ),
          (Badge.century, 'century', TmsIcons.star, DesignColor.purple),
        ])
          SizedBox(
            width: (size.maxWidth - 20) / 3,
            child: Opacity(
              opacity: earned.contains(badge) ? 1 : .45,
              child: DesignCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 14,
                ),
                child: Column(
                  spacing: 8,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: earned.contains(badge)
                          ? color
                          : context.raised,
                      foregroundColor: earned.contains(badge)
                          ? DesignColor.ink
                          : context.muted,
                      child: Icon(icon, size: 18),
                    ),
                    Text(
                      context.tr('profile.medals.$key.title'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      context.tr('profile.medals.$key.detail'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
