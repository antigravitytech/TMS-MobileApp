import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../../core/config/environment.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/application/workspace_preview.dart';
import 'widgets/profile_avatar_picker.dart';
import '../../../shared/design/brand_check_painter.dart';

part 'widgets/business_ready_confetti.dart';
part 'widgets/business_ready_cards.dart';

class BusinessReadyScreen extends ConsumerStatefulWidget {
  const BusinessReadyScreen({super.key});

  @override
  ConsumerState<BusinessReadyScreen> createState() =>
      _BusinessReadyScreenState();
}

class _BusinessReadyScreenState extends ConsumerState<BusinessReadyScreen>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2750),
  )..forward();

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  double _phase(int delay, int duration, [Curve curve = DesignMotion.curve]) {
    if (MediaQuery.disableAnimationsOf(context)) return 1;
    final elapsed = motion.value * 2750;
    return curve.transform(((elapsed - delay) / duration).clamp(0, 1));
  }

  Widget _rise(int delay, Widget child) => AnimatedBuilder(
    animation: motion,
    child: child,
    builder: (context, child) {
      final value = _phase(delay, 550);
      return Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: child,
        ),
      );
    },
  );

  Widget _pop(int delay, Widget child) => AnimatedBuilder(
    animation: motion,
    child: child,
    builder: (context, child) {
      final value = _phase(delay, 500);
      final scale = value < .6
          ? .5 + .58 * value / .6
          : 1.08 - .08 * (value - .6) / .4;
      return Opacity(
        opacity: value,
        child: Transform.scale(scale: scale, child: child),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final preview = ref.watch(workspacePreviewProvider);
    final due = preview.tasks
        .where(
          (task) =>
              task.group == 'Mine' &&
              task.due == 'Today' &&
              task.status != 'Completed',
        )
        .length;
    final reviews = preview.reviewQueue.length;
    // A new live account: its own name and workspace, and nothing waiting
    // yet, so the summary of tasks, reviews and reports isn't shown.
    final live = ref.watch(environmentProvider).isLive;
    final account = live ? ref.watch(accountSessionProvider) : null;
    final firstName = account?.firstName ?? preview.firstName;
    final workspaceName = live
        ? ref.watch(accountWorkspacesProvider).value?.firstOrNull?.name ?? ''
        : preview.workspace;
    final showSummary = !live && (due > 0 || reviews > 0);
    // Until the workspace is approved the dashboard stays closed: this page
    // says so and waits. The workspace list re-checks every 30 seconds.
    final workspaces = live ? ref.watch(accountWorkspacesProvider).value : null;
    final awaiting =
        live &&
        (workspaces == null ||
            !workspaces.any((w) => w.approval == 'approved'));
    final locale = context.locale.toString();
    final number = NumberFormat.decimalPattern(locale);
    final formattedTime = DateFormat.jm(
      locale,
    ).format(DateTime(2000, 1, 1, 17));
    final time = context.locale.languageCode == 'en'
        ? formattedTime.toLowerCase()
        : formattedTime;
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (!MediaQuery.disableAnimationsOf(context))
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: motion,
                                builder: (_, _) => CustomPaint(
                                  painter: _Confetti(motion.value * 2750),
                                ),
                              ),
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 20),
                            Center(
                              child: _pop(
                                0,
                                Container(
                                  width: 112,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: DesignColor.purple,
                                    borderRadius: BorderRadius.circular(36),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: DesignColor.purple,
                                        blurRadius: 60,
                                        spreadRadius: -20,
                                        offset: Offset(0, 30),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: AnimatedBuilder(
                                    animation: motion,
                                    builder: (_, _) => CustomPaint(
                                      size: const Size.square(56),
                                      painter: BrandCheckPainter(
                                        _phase(300, 700, Curves.easeOut),
                                        color: DesignColor.ink,
                                        width: 2.6,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 30),
                            _rise(
                              120,
                              Text(
                                context.tr(
                                  'business_ready.title',
                                  namedArgs: {'name': firstName},
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                  letterSpacing: -.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _rise(
                              180,
                              Text(
                                context.tr(
                                  'business_ready.description',
                                  namedArgs: {'workspace': workspaceName},
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  height: 1.38,
                                  color: context.profileSetupMuted,
                                ),
                              ),
                            ),
                            if (awaiting) ...[
                              const SizedBox(height: 26),
                              _rise(
                                240,
                                _AwaitingApproval(workspace: workspaceName),
                              ),
                            ],
                            if (showSummary) ...[
                              const SizedBox(height: 26),
                              _rise(
                                240,
                                _ReadyList(
                                  rows: [
                                    (
                                      TmsIcons.checkSquare,
                                      DesignColor.blue,
                                      context.plural(
                                        'business_ready.due',
                                        due,
                                        name: 'count',
                                      ),
                                    ),
                                    (
                                      TmsIcons.checkCircle,
                                      DesignColor.amber,
                                      context.tr(
                                        'business_ready.review',
                                        namedArgs: {
                                          'count': number.format(reviews),
                                        },
                                      ),
                                    ),
                                    (
                                      TmsIcons.edit,
                                      DesignColor.teal,
                                      context.tr(
                                        'business_ready.report',
                                        namedArgs: {'time': time},
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: _pop(
                    300,
                    TmsButton(
                      label: context.tr('business_ready.open'),
                      trailingIcon: TmsIcons.arrowForward,
                      onPressed: awaiting
                          ? null
                          : () => TmsRoute.home.reset(context),
                    ),
                  ),
                ),
                if (live)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: context.muted,
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: () => confirmSignOut(context, ref),
                      child: Text(context.tr('common.sign_out')),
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
