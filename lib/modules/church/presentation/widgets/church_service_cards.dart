part of 'church_services.dart';

/// Who's serving at the next service, as on the web: each role with the
/// person filling it, or "Pick someone" while it's open, and how many roles
/// are filled.
class ChurchServingCard extends StatelessWidget {
  const ChurchServingCard(this.serve, {super.key});

  /// `[name, role]` pairs; an empty name is an open role.
  final List<List<String>> serve;

  @override
  Widget build(BuildContext c) {
    final filled = serve.where((slot) => slot.first.trim().isNotEmpty).length;
    return KitCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.tr('church.serving'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              KitStatus(
                '$filled/${serve.length}',
                filled == serve.length ? KitColor.done : KitColor.progress,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Two to a row, each sized to its text, so long roles and names
          // shorten instead of breaking mid-word.
          LayoutBuilder(
            builder: (context, box) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final [name, role] in serve)
                  SizedBox(
                    width: (box.maxWidth - 8) / 2,
                    child: _ServingSlot(name: name.trim(), role: role),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServingSlot extends StatelessWidget {
  const _ServingSlot({required this.name, required this.role});
  final String name, role;

  @override
  Widget build(BuildContext c) {
    final open = name.isEmpty;
    // The web's default roles are translated; others are as typed.
    final roleKey = 'church.roster_roles.$role';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: open ? null : c.foreground.withValues(alpha: .04),
        border: open ? Border.all(color: c.outline) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 8,
        children: [
          if (open)
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: DesignColor.purple.withValues(alpha: .14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                TmsIcons.add,
                size: 15,
                color: DesignColor.purple,
              ),
            )
          else
            DesignAvatar(
              kitPerson(name).$1,
              size: 28,
              color: kitPerson(name).$2,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  trExists(roleKey) ? c.tr(roleKey) : role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                Text(
                  open ? c.tr('church.live.pick_someone') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: open ? c.muted : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The last few services' head counts as bars, the newest in teal.
class ChurchTrendCard extends StatelessWidget {
  const ChurchTrendCard(this.view, {super.key});
  final ChurchView view;

  @override
  Widget build(BuildContext c) {
    final trend = view.trend;
    final locale = c.locale.toString();
    final most = trend.fold(
      1,
      (m, s) => s.field('attendance') > m ? s.field('attendance') : m,
    );
    return KitCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.tr('church.trend'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                c.plural('church.last_services', trend.length),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ],
          ),
          SizedBox(
            height: 118,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 10,
              children: [
                for (final (i, s) in trend.indexed)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 6,
                      children: [
                        Text(
                          '${s.field('attendance')}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: 70 * s.field('attendance') / most,
                          ),
                          duration: const Duration(milliseconds: 600),
                          curve: DesignMotion.curve,
                          builder: (_, h, _) => Container(
                            height: h,
                            decoration: BoxDecoration(
                              color: i == trend.length - 1
                                  ? DesignColor.teal
                                  : DesignColor.purple.withValues(alpha: .85),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8),
                                bottom: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          DateUtils.isSameDay(s.date, view.today)
                              ? c.tr('common.today')
                              : DateFormat.MMMd(locale).format(s.date!),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Services already held, newest first, with their head counts. Those who
/// record attendance can count or correct each one.
class ChurchPastServices extends StatelessWidget {
  const ChurchPastServices({super.key, required this.view, this.onCount});
  final ChurchView view;
  final ValueChanged<WorkspaceRecord>? onCount;

  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
        child: Text(
          c.tr('church.live.past_services').toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: c.muted,
          ),
        ),
      ),
      KitList(
        children: [
          for (final s in view.past.take(8))
            DatedRow(
              key: ValueKey(s.id),
              date: s.date!,
              title: s.title,
              meta: s.field('attendance') > 0
                  ? [
                      c.plural('church.live.people', s.field('attendance')),
                      if (s.field('firstTimers') > 0)
                        c.tr(
                          'church.live.new_people',
                          namedArgs: {'n': '${s.field('firstTimers')}'},
                        ),
                    ].join(' · ')
                  : c.tr('church.live.not_counted'),
              trailing: switch (onCount) {
                final count? => TextButton(
                  onPressed: () => count(s),
                  child: Text(
                    c.tr(
                      s.field('attendance') > 0
                          ? 'church.live.edit_count'
                          : 'church.live.count',
                    ),
                  ),
                ),
                null => null,
              },
            ),
        ],
      ),
    ],
  );
}
