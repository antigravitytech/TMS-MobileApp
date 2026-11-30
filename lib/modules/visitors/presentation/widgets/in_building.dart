part of '../self_checkin_screen.dart';

/// The roll call: everyone inside now, for a head count or evacuation.
class _InBuilding extends ConsumerWidget {
  const _InBuilding();

  Future<void> _checkOut(
    BuildContext context,
    WidgetRef ref,
    GuestVisit v,
  ) async {
    final named = {'name': v.guest.split(' ').first};
    if (!await showTmsConfirmDialog(
      context,
      title: context.tr('visitors.checkin.check_out_title', namedArgs: named),
      message: context.tr(
        'visitors.checkin.check_out_body',
        namedArgs: {'time': _time(context, v.checkInAt)},
      ),
      confirmLabel: context.tr('visitors.checkin.check_out'),
      icon: TmsIcons.logout,
    )) {
      return;
    }
    if (!context.mounted) return;
    final toast = context.tr('visitors.checkin.checked_out', namedArgs: named);
    try {
      await ref.read(inBuildingProvider.notifier).checkOut(v);
      if (context.mounted) designToast(context, toast);
    } catch (error) {
      if (context.mounted) designToast(context, deskError(context, error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(inBuildingProvider);
    final caps = ref.watch(visitCapabilitiesProvider).value;
    final data = async.value;
    if (data == null && !async.hasError) return const AdminLoading();
    if (data == null) {
      return AdminError(
        message: deskError(context, async.error),
        onRetry: () => ref.invalidate(inBuildingProvider),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignCard(
          color: Color.alphaBlend(
            DesignColor.green.withValues(alpha: .12),
            context.panel,
          ),
          child: Row(
            spacing: 14,
            children: [
              Text(
                '${data.people}',
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: DesignColor.green,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      context.plural(
                        'visitors.checkin.people_inside',
                        data.people,
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    DesignLabel(
                      context.plural(
                        'visitors.checkin.visits_open',
                        data.visits.length,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        DesignLabel(context.tr('visitors.checkin.refresh_hint')),
        if (data.visits.isEmpty)
          DesignEmpty(
            context.tr('common.nothing_here'),
            context.tr('visitors.checkin.inside_empty'),
            icon: TmsIcons.building,
          )
        else
          DesignSection(
            children: [
              for (final v in data.visits)
                DesignTile(
                  key: ValueKey(v.id),
                  leading: DesignAvatar(
                    kitPerson(v.guest).$1,
                    color: kitPerson(v.guest).$2,
                    size: 40,
                  ),
                  title: [
                    v.guest,
                    if (v.partySize > 1)
                      context.plural('visitors.checkin.group_of', v.partySize),
                  ].join(' · '),
                  subtitle: [
                    if (v.host.isNotEmpty) v.host,
                    if (v.location.isNotEmpty) v.location,
                    context.tr(
                      'visitors.checkin.since',
                      namedArgs: {'time': _time(context, v.checkInAt)},
                    ),
                  ].join(' · '),
                  trailing: caps?.checkout == true
                      ? KitMiniButton(
                          context.tr('visitors.checkin.check_out'),
                          onPressed: () => _checkOut(context, ref, v),
                        )
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}
