import '../../../shared/kit/build_progress.dart';
import '../../../shared/kit/qr_painter.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';

part 'widgets/workspace_invite.dart';

class BuildingScreen extends ConsumerStatefulWidget {
  const BuildingScreen({super.key});
  @override
  ConsumerState<BuildingScreen> createState() => _BuildingScreenState();
}

class _BuildingScreenState extends ConsumerState<BuildingScreen>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..forward();

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final space = ref.watch(localWorkspacesProvider).value?.active;
    final name = space == null
        ? context.tr('common.family')
        : workspaceName(context, space);
    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final step = (animation.value * 4).floor();
                if (step == 4 || MediaQuery.disableAnimationsOf(context)) {
                  return _WorkspaceInvite(
                    name: name,
                    kind: space?.kind ?? WorkspaceKind.family,
                  );
                }
                final ms = animation.value * 3600;
                double phase(double start, double duration) => DesignMotion
                    .curve
                    .transform(((ms - start) / duration).clamp(0, 1));
                Widget rise(int delay, Widget child) {
                  final t = phase(delay.toDouble(), 550);
                  return Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - t)),
                      child: child,
                    ),
                  );
                }

                final scale = ms < 300
                    ? .5 + .58 * phase(0, 300)
                    : 1.08 - .08 * phase(300, 200);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  children: [
                    Center(
                      child: Opacity(
                        opacity: phase(0, 300),
                        child: Transform.scale(
                          scale: scale,
                          child: BuildRing(
                            progress: step / 3,
                            turn: animation.value * 3.6 / 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    rise(
                      60,
                      Text(
                        context.tr('building.title'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    rise(
                      120,
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.muted),
                      ),
                    ),
                    const SizedBox(height: 30),
                    for (final (index, key) in [
                      'roles',
                      'templates',
                      'home',
                    ].indexed)
                      BuildStep(
                        label: context.tr('building.$key'),
                        state: step.compareTo(index),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
