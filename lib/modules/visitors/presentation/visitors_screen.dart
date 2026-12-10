import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/tms_text_field.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/qr_painter.dart';
import '../../../router/tms_routes.dart';
import '../../admin/application/admin_controller.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/visitors_controller.dart';
import '../application/guest_visits_controller.dart';
import '../../../core/config/environment.dart';
import '../domain/visit_pass.dart';
import '../../../core/services/browser_service.dart';
import '../../authentication/application/account_session.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';

part 'widgets/visitor_cards.dart';
part 'widgets/guest_invitation.dart';

/// A failed request in words; refusals use the server's sentence.
String _visitorError(BuildContext context, Object? error) =>
    error is VisitorRefused ? error.detail : taskErrorMessage(context, error);

class VisitorsScreen extends ConsumerStatefulWidget {
  const VisitorsScreen({super.key});
  @override
  ConsumerState<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends ConsumerState<VisitorsScreen> {
  /// Guests I answered on this visit, shown as a confirmation.
  final answered = <String, GuestAnswer>{};

  Future<void> answer(VisitPass pass, GuestAnswer decision) async {
    try {
      final options = await _answerOptions(context, decision);
      if (options == null || !mounted) return;
      await ref
          .read(visitorsProvider.notifier)
          .answer(pass, decision, minutes: options.minutes, note: options.note);
      if (mounted) setState(() => answered[pass.id] = decision);
    } catch (error) {
      if (mounted) designToast(context, _visitorError(context, error));
    }
  }

  Future<void> _manage(VisitPass pass) async {
    final allowed = pass.canAnswer || pass.canDesk;
    final creator =
        pass.createdBy.isNotEmpty &&
        ref.read(accountSessionProvider)?.id == pass.createdBy;
    final actions = [
      if (allowed &&
          pass.status == 'expected' &&
          DateUtils.isSameDay(pass.validOn, DateTime.now()))
        PassAction.arrive,
      if (allowed && {'waiting', 'on_hold', 'hold_over'}.contains(pass.status))
        PassAction.ping,
      if (allowed &&
          {'admitted', 'waiting', 'on_hold', 'hold_over'}.contains(pass.status))
        PassAction.inside,
      if (allowed && pass.status != 'expected') PassAction.leave,
      if (pass.open && (allowed || creator)) PassAction.cancel,
    ];
    final action = await designSheet<PassAction>(
      context,
      title: pass.guest,
      builder: (sheet) => Column(
        children: [
          SelectableText(pass.code),
          for (final action in actions)
            DesignTile(
              title: context.tr('visitors.desk.action.${action.action}'),
              onTap: () => Navigator.pop(sheet, action),
            ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    if (action == PassAction.cancel &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('visitors.desk.action.cancel'),
          message: pass.guest,
          confirmLabel: context.tr('visitors.desk.action.cancel'),
          icon: TmsIcons.close,
          destructive: true,
        )) {
      return;
    }
    if (!mounted) return;
    try {
      await ref.read(visitorsProvider.notifier).act(pass, action);
    } catch (error) {
      if (mounted) designToast(context, _visitorError(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(visitorsProvider);
    final passes = async.value;
    final waiting = [
      for (final p in passes ?? const <VisitPass>[])
        if (p.needsAnswer || answered.containsKey(p.id)) p,
    ];
    final expected = [
      for (final p in passes ?? const <VisitPass>[])
        if (p.status == 'expected') p,
    ]..sort((a, b) => a.validOn.compareTo(b.validOn));
    return DesignPage(
      title: context.tr('common.visitors'),
      subtitleBelow: true,
      subtitle: context.tr(
        'visitors.invite_guests_and_answer_when_they_arrive',
      ),
      actions: [
        if (ref.watch(canManageWorkspaceProvider) ||
            (ref.watch(environmentProvider).isLive &&
                ref.watch(visitCapabilitiesProvider).value?.view == true))
          KitIconButton(
            icon: TmsIcons.badge,
            tooltip: context.tr('visitors.desk.open'),
            onPressed: () => TmsRoute.frontDesk.open(context),
          ),
      ],
      footer: DesignButton(
        context.tr('visitors.invite_a_guest'),
        icon: TmsIcons.add,
        onPressed: passes == null ? null : invite,
      ),
      children: [
        if (passes == null && !async.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (passes == null) ...[
          DesignLabel(_visitorError(context, async.error), centered: true),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(visitorsProvider),
          ),
        ] else ...[
          _VisitorHeading(context.tr('visitors.waiting_for_you')),
          if (waiting.isEmpty)
            DesignCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: DesignLabel(
                context.tr('visitors.nobody_waiting'),
                centered: true,
              ),
            ),
          for (final pass in waiting)
            AnimatedSwitcher(
              key: ValueKey(pass.id),
              duration: DesignMotion.duration(context, DesignMotion.page),
              child: switch (pass.needsAnswer ? null : answered[pass.id]) {
                null => _WaitingVisitor(
                  pass: pass,
                  onDecision: (decision) => answer(pass, decision),
                ),
                final decision => _AnsweredVisitor(
                  key: ValueKey(decision),
                  name: pass.guest.split(' ').first,
                  decision: decision,
                ),
              },
            ),
          if (passes.any(
            (p) => const {'admitted', 'on_hold', 'inside'}.contains(p.status),
          )) ...[
            _VisitorHeading(context.tr('common.today')),
            for (final pass in passes.where(
              (p) => const {'admitted', 'on_hold', 'inside'}.contains(p.status),
            ))
              DesignTile(
                title: pass.guest,
                subtitle: context.tr('visitors.desk.status.${pass.status}'),
                onTap: () => _manage(pass),
              ),
          ],
          _VisitorHeading(context.tr('visitors.expected')),
          if (expected.isEmpty)
            DesignCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: DesignLabel(
                context.tr('visitors.nobody_expected'),
                centered: true,
              ),
            )
          else
            DesignSection(
              children: [
                for (final pass in expected)
                  Padding(
                    key: ValueKey(pass.id),
                    padding: const EdgeInsets.all(16),
                    child: InkWell(
                      onTap: () => _manage(pass),
                      child: Row(
                        children: [
                          DesignAvatar(
                            kitPerson(pass.guest).$1,
                            color: kitPerson(pass.guest).$2,
                            size: 36,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pass.guest,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    _visitDay(context, pass.validOn),
                                    if (pass.purpose.isNotEmpty) pass.purpose,
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: context.raised,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              pass.code,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.muted,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}
