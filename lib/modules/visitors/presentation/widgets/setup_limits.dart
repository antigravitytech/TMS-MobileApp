part of '../visitor_setup_screen.dart';

/// Who guests can pick as a host, with the chosen few when custom.
class _HostScope extends ConsumerWidget {
  const _HostScope({required this.settings, required this.onChanged});
  final CheckinSettings settings;
  final ValueChanged<CheckinSettings> onChanged;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = settings;
    final people = s.hostScope == HostScope.custom
        ? ref.watch(routineTargetsProvider).value?.people
        : null;
    return TmsFormSection(
      label: context.tr('visitors.setup.host_scope'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          DesignChoices(
            scroll: false,
            items: [
              for (final scope in HostScope.values)
                context.tr('visitors.setup.scope.${scope.name}'),
            ],
            selected: s.hostScope.index,
            onChanged: (i) =>
                onChanged(s.copyWith(hostScope: HostScope.values[i])),
          ),
          if (s.hostScope == HostScope.custom)
            people == null
                ? const LinearProgressIndicator()
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, name) in people)
                        TmsChip(
                          label: name,
                          compact: true,
                          selected: s.hostIds.contains(id),
                          onTap: () => onChanged(
                            s.copyWith(
                              hostIds: s.hostIds.contains(id)
                                  ? ([...s.hostIds]..remove(id))
                                  : [...s.hostIds, id],
                            ),
                          ),
                        ),
                    ],
                  ),
        ],
      ),
    );
  }
}

/// Abuse limits on the public check-in page.
class _Limits extends StatelessWidget {
  const _Limits({required this.settings, required this.onEdit});
  final CheckinSettings settings;

  /// Applies a typed change to the latest edit, without rebuilding.
  final void Function(CheckinSettings Function(CheckinSettings, int)) onEdit;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final fields =
        <(String, int, CheckinSettings Function(CheckinSettings, int))>[
          ('limit_phone', s.perPhone, (c, n) => c.copyWith(perPhone: n)),
          ('limit_org', s.perOrg, (c, n) => c.copyWith(perOrg: n)),
          (
            'limit_codes',
            s.codeAttempts,
            (c, n) => c.copyWith(codeAttempts: n),
          ),
          ('limit_flag', s.flagUnder, (c, n) => c.copyWith(flagUnder: n)),
        ];
    return TmsFormSection(
      label: context.tr('visitors.checkin.limits'),
      helper: context.tr('visitors.checkin.limit_flag_body'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.field,
        children: [
          for (final (key, value, apply) in fields)
            TmsTextField(
              label: context.tr('visitors.checkin.$key'),
              initialValue: '$value',
              keyboardType: TextInputType.number,
              onChanged: (v) =>
                  onEdit((c, _) => apply(c, int.tryParse(v.trim()) ?? 0)),
            ),
        ],
      ),
    );
  }
}
