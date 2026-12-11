part of '../live_estate_screen.dart';

/// Live Gate passes tab. The gate desk finds codes, lets walk-ins in and
/// moves guests through the gate; residents answer and invite their guests.
class _LiveEstateGate extends ConsumerWidget {
  const _LiveEstateGate({required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = estateGateProvider(workspaceId);
    final snapshot = ref.watch(provider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _estateLoadFeedback(context, error, () => ref.invalidate(provider)),
        ],
      ),
      data: (gate) {
        final waiting = [
          for (final p in gate.passes)
            if (p.needsAnswer) p,
        ];
        final rest = [
          for (final p in gate.passes)
            if (!p.needsAnswer && (gate.desk || p.open)) p,
        ];
        return RefreshIndicator(
          onRefresh: () => ref
              .refresh(provider.future)
              .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              20,
              14,
              20,
              DesignSpace.fabClearance,
            ),
            children: [
              specialIntro(
                context,
                gate.desk ? 'estate.gate.desk_intro' : 'estate.passes_intro',
              ),
              if (gate.desk)
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: TmsButton(
                        label: context.tr('estate.gate.find_code'),
                        onPressed: () => _showFindPass(context, workspaceId),
                      ),
                    ),
                    Expanded(
                      child: TmsButton(
                        label: context.tr('estate.gate.walk_in'),
                        outlined: true,
                        onPressed: () => _showGatePassForm(
                          context,
                          workspaceId,
                          walkIn: true,
                        ),
                      ),
                    ),
                  ],
                )
              else
                TmsButton(
                  label: context.tr('estate.new_pass_title'),
                  onPressed: () => _showGatePassForm(context, workspaceId),
                ),
              const SizedBox(height: 16),
              if (waiting.isNotEmpty) ...[
                _GateHeading(context.tr('visitors.waiting_for_you')),
                for (final pass in waiting)
                  _GatePassCard(workspaceId: workspaceId, pass: pass),
              ],
              _GateHeading(
                context.tr(
                  gate.desk ? 'estate.gate.today' : 'estate.gate.my_passes',
                ),
              ),
              if (rest.isEmpty)
                DesignLabel(context.tr('estate.gate.none'))
              else
                for (final pass in rest)
                  _GatePassCard(workspaceId: workspaceId, pass: pass),
            ],
          ),
        );
      },
    );
  }
}

class _GateHeading extends StatelessWidget {
  const _GateHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );
}

/// One pass: guest, code, desk and status, with the steps this person may
/// take. The server still checks every step and explains a refusal.
class _GatePassCard extends ConsumerWidget {
  const _GatePassCard({required this.workspaceId, required this.pass});

  final String workspaceId;
  final VisitPass pass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.read(estateGateProvider(workspaceId).notifier);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final forToday = !pass.validOn.isAfter(today);

    Future<void> run(Future<VisitPass> Function() step, String? done) async {
      try {
        await step();
        if (done != null && context.mounted) {
          designToast(
            context,
            context.tr(done, namedArgs: {'name': pass.guest}),
          );
        }
      } on Exception catch (error) {
        if (context.mounted) designToast(context, _gateError(context, error));
      }
    }

    final answer = pass.needsAnswer;
    final s = pass.status;
    final steps = <(String, VoidCallback)>[
      if (answer) ...[
        (
          'visitors.come_in',
          () => run(
            () => gate.answer(pass, GuestAnswer.admit),
            'visitors.asked_to_come',
          ),
        ),
        (
          'visitors.wait_10_min',
          () => run(
            () => gate.answer(pass, GuestAnswer.hold),
            'visitors.asked_to_wait',
          ),
        ),
        (
          'visitors.not_today',
          () => run(
            () => gate.answer(pass, GuestAnswer.decline),
            'visitors.told_not_today',
          ),
        ),
      ],
      if (pass.canDesk) ...[
        if (s == 'expected' && forToday)
          (
            'estate.gate.arrived',
            () => run(() => gate.act(pass, PassAction.arrive), null),
          ),
        if (s == 'on_hold' || s == 'hold_over')
          (
            'estate.gate.ping',
            () => run(() => gate.act(pass, PassAction.ping), null),
          ),
        if (const {'admitted', 'waiting', 'on_hold', 'hold_over'}.contains(s))
          (
            'estate.gate.inside',
            () => run(() => gate.act(pass, PassAction.inside), null),
          ),
        if (s == 'inside')
          (
            'estate.gate.left',
            () => run(() => gate.act(pass, PassAction.leave), null),
          ),
      ],
      if (s == 'expected')
        (
          'estate.gate.cancel',
          () => run(() => gate.act(pass, PassAction.cancel), null),
        ),
    ];

    final details = [
      if (pass.desk.isNotEmpty) pass.desk,
      if (pass.host.isNotEmpty) pass.host,
      if (pass.purpose.isNotEmpty) pass.purpose,
      if (!forToday || s == 'expected')
        DateFormat.MMMEd(context.locale.toString()).format(pass.validOn),
    ];
    return Padding(
      key: ValueKey(pass.id),
      padding: const EdgeInsets.only(bottom: 10),
      child: KitCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    pass.partySize > 1
                        ? '${pass.guest} (+${pass.partySize - 1})'
                        : pass.guest,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                KitStatus(context.tr('estate.gate.status.$s'), switch (s) {
                  'waiting' || 'hold_over' => KitColor.overdue,
                  'admitted' || 'inside' => KitColor.done,
                  'on_hold' => KitColor.submitted,
                  _ => context.muted,
                }),
              ],
            ),
            Text(
              '${context.tr('estate.gate_code')}: ${pass.code}',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (details.isNotEmpty) DesignLabel(details.join(' · ')),
            if (steps.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, onTap) in steps)
                    TextButton(
                      onPressed: onTap,
                      child: Text(context.tr(label)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

String _gateError(BuildContext context, Object error) => switch (error) {
  VisitorRefused(:final detail) => detail,
  GatePassInputError.name => context.tr('estate.gate.name_required'),
  GatePassInputError.party => context.tr('estate.gate.party_invalid'),
  GatePassInputError.desk => context.tr('estate.gate.desk_required'),
  _ => _estateError(context, error),
};
