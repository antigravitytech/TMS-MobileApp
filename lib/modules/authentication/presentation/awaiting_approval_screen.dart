import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/build_progress.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../application/account_session.dart';
import '../domain/account.dart';
import 'widgets/sign_out.dart';

/// Shown in place of Home while none of the account's workspaces is
/// approved, after sign-up or sign-in, for every workspace type. The list
/// re-checks on its own, and Home opens once a workspace is approved.
///
/// Sign-in that the server refused for approval has no session, so it
/// passes [declined], the server's [message], and its own [onRefresh] and
/// [onSignOut] instead of a workspace list.
class AwaitingApprovalScreen extends ConsumerWidget {
  const AwaitingApprovalScreen({
    super.key,
    this.workspaces = const [],
    this.declined = false,
    this.message,
    this.onRefresh,
    this.onSignOut,
    this.autoCheck = true,
  });

  /// Whether approval is re-checked here. Off where nothing can be retried,
  /// such as a single-use social sign-in.
  final bool autoCheck;
  final List<AccountWorkspace> workspaces;
  final bool declined;
  final String? message;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountSessionProvider);
    final pending = workspaces.where((w) => w.approval == 'pending').toList();
    final declined = workspaces.isEmpty ? this.declined : pending.isEmpty;
    final shown = declined ? workspaces.firstOrNull : pending.firstOrNull;
    final name = shown?.name ?? '';
    final reason = shown?.rejectionReason?.trim();
    final accent = declined ? DesignColor.red : DesignColor.amber;
    final tr = context.tr;
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: RefreshIndicator(
                    notificationPredicate: (_) => autoCheck,
                    onRefresh:
                        onRefresh ??
                        () => ref
                            .refresh(accountWorkspacesProvider.future)
                            .then<void>((_) {}, onError: (Object _) {}),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                      children: [
                        Center(
                          child: _ApprovalPulse(
                            color: accent,
                            icon: declined ? TmsIcons.close : TmsIcons.timer,
                            still: declined,
                          ),
                        ),
                        const SizedBox(height: 30),
                        DesignRise(
                          order: 1,
                          child: Text(
                            tr(
                              declined
                                  ? 'approval.declined_title'
                                  : 'approval.title',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.7,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DesignRise(
                          order: 2,
                          child: Text(
                            message ??
                                (declined
                                    ? reason != null && reason.isNotEmpty
                                          ? reason
                                          : tr(
                                              'approval.declined_body',
                                              namedArgs: {'workspace': name},
                                            )
                                    : tr(
                                        'approval.body',
                                        namedArgs: {
                                          'name': account?.firstName ?? '',
                                          'workspace': name,
                                        },
                                      )),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        for (final (index, (key, state)) in [
                          ('approval.step_account', 1),
                          ('approval.step_submitted', 1),
                          (
                            declined
                                ? 'approval.step_declined'
                                : 'approval.step_review',
                            declined ? -1 : 0,
                          ),
                        ].indexed)
                          DesignRise(
                            order: 3 + index,
                            child: BuildStep(label: tr(key), state: state),
                          ),
                        if (workspaces.length > 1) ...[
                          const SizedBox(height: 12),
                          DesignRise(
                            order: 6,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final workspace in workspaces)
                                  TmsChip(
                                    label: workspace.name,
                                    compact: true,
                                    dot: true,
                                    color: switch (workspace.approval) {
                                      'approved' => DesignColor.green,
                                      'rejected' => DesignColor.red,
                                      _ => DesignColor.amber,
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ],
                        if (!declined && autoCheck) ...[
                          const SizedBox(height: 18),
                          DesignRise(
                            order: 7,
                            child: Text(
                              tr('approval.auto_check'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.muted,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: DesignRise(
                    order: 8,
                    child: TmsButton(
                      outlined: true,
                      label: tr('common.sign_out'),
                      onPressed:
                          onSignOut ?? () => confirmSignOut(context, ref),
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

/// The status tile with soft ripples spreading out from it while the
/// review is under way.
class _ApprovalPulse extends StatefulWidget {
  const _ApprovalPulse({
    required this.color,
    required this.icon,
    required this.still,
  });
  final Color color;
  final IconData icon;
  final bool still;

  @override
  State<_ApprovalPulse> createState() => _ApprovalPulseState();
}

class _ApprovalPulseState extends State<_ApprovalPulse>
    with SingleTickerProviderStateMixin {
  late final _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !widget.still && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_ripple.isAnimating) _ripple.repeat();
    if (!animate) _ripple.stop();
  }

  @override
  void didUpdateWidget(_ApprovalPulse old) {
    super.didUpdateWidget(old);
    didChangeDependencies();
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .6, end: 1),
    duration: DesignMotion.duration(context, const Duration(milliseconds: 520)),
    curve: Curves.easeOutBack,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: CustomPaint(
      painter: _RipplePainter(_ripple, widget.color),
      child: SizedBox.square(
        dimension: 170,
        child: Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: widget.color.withValues(alpha: .5)),
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: .25),
                  blurRadius: 36,
                  spreadRadius: -8,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Icon(widget.icon, color: widget.color, size: 34),
          ),
        ),
      ),
    ),
  );
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.ripple, this.color) : super(repaint: ripple);
  final Animation<double> ripple;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    // A faint resting ring, then two ripples half a cycle apart.
    canvas.drawCircle(center, 58, pen..color = color.withValues(alpha: .18));
    for (final offset in const [0.0, .5]) {
      final t = (ripple.value + offset) % 1;
      final radius = 44 + 41 * Curves.easeOut.transform(t);
      final alpha = .45 * math.pow(1 - t, 1.4);
      canvas.drawCircle(
        center,
        radius,
        pen..color = color.withValues(alpha: alpha.toDouble()),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.color != color;
}
