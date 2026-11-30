part of '../visitor_setup_screen.dart';

Color _roleColor(BuildContext context, GuestRole role) => switch (role) {
  GuestRole.full => DesignColor.amber,
  GuestRole.security => DesignColor.red,
  GuestRole.reception => DesignColor.teal,
  GuestRole.none => context.muted,
};

/// Who can see guests, and their guest role.
class _Access extends ConsumerWidget {
  const _Access();

  Future<void> _pick(BuildContext context, WidgetRef ref, GuestAccess p) async {
    final role = await designSheet<GuestRole>(
      context,
      title: p.name,
      builder: (sheet) => DesignSection(
        children: [
          for (final r in [
            GuestRole.security,
            GuestRole.reception,
            GuestRole.none,
          ])
            DesignTile(
              title: context.tr('visitors.setup.roles.${r.name}'),
              trailing: r == p.role
                  ? const Icon(TmsIcons.check, color: DesignColor.purple)
                  : null,
              onTap: () => Navigator.pop(sheet, r),
            ),
        ],
      ),
    );
    if (role == null || role == p.role || !context.mounted) return;
    final toast = context.tr(
      'visitors.setup.access_saved',
      namedArgs: {
        'name': p.name.split(' ').first,
        'role': context.tr('visitors.setup.roles.${role.name}').toLowerCase(),
      },
    );
    try {
      await ref.read(guestAccessProvider.notifier).set(p, role);
      if (context.mounted) designToast(context, toast);
    } catch (error) {
      if (context.mounted) _setupError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(guestAccessProvider).value;
    return TmsFormSection(
      label: context.tr('visitors.setup.access'),
      helper: context.tr('visitors.setup.access_body'),
      child: people == null
          ? const LinearProgressIndicator()
          : DesignSection(
              children: [
                for (final p in people)
                  DesignTile(
                    leading: DesignAvatar(
                      kitPerson(p.name).$1,
                      color: kitPerson(p.name).$2,
                      size: 36,
                    ),
                    title: p.name,
                    subtitle: p.email,
                    trailing: Text(
                      context.tr('visitors.setup.roles.${p.role.name}'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _roleColor(context, p.role),
                      ),
                    ),
                    onTap: p.role == GuestRole.full
                        ? null
                        : () => _pick(context, ref, p),
                  ),
              ],
            ),
    );
  }
}

class _Audit extends ConsumerStatefulWidget {
  const _Audit();
  @override
  ConsumerState<_Audit> createState() => _AuditState();
}

class _AuditState extends ConsumerState<_Audit> {
  String? _action;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(guestAuditProvider(_action));
    final entries = async.value;
    final when = DateFormat('d MMM · HH:mm', context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TmsChipRow(
          padding: 0,
          children: [
            TmsChip(
              label: context.tr('visitors.setup.audit_any'),
              selected: _action == null,
              onTap: () => setState(() => _action = null),
            ),
            for (final a in guestAuditActions)
              TmsChip(
                label: context.tr('visitors.setup.actions.$a'),
                selected: _action == a,
                onTap: () => setState(() => _action = a),
              ),
          ],
        ),
        if (entries == null && !async.hasError)
          const AdminLoading()
        else if (entries == null)
          AdminError(
            message: deskError(context, async.error),
            onRetry: () => ref.invalidate(guestAuditProvider(_action)),
          )
        else if (entries.isEmpty)
          DesignEmpty(
            context.tr('visitors.setup.audit_empty'),
            context.tr('visitors.setup.audit_empty_body'),
            icon: TmsIcons.shieldTick,
          )
        else
          DesignSection(
            children: [
              for (final e in entries)
                DesignTile(
                  icon: TmsIcons.shieldTick,
                  title: context.tr('visitors.setup.actions.${e.action}'),
                  subtitle: [
                    if (e.detail.isNotEmpty) e.detail,
                    [
                      if (e.actor.isNotEmpty) e.actor,
                      when.format(e.at),
                    ].join(' · '),
                  ].join('\n'),
                ),
            ],
          ),
      ],
    );
  }
}
