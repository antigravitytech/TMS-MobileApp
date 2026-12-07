part of '../family_task_form.dart';

/// The burst of emoji and the tick shown once the task is added.
class _FamilyTaskAdded extends StatelessWidget {
  const _FamilyTaskAdded({
    required this.emoji,
    required this.names,
    required this.count,
    required this.onClose,
    required this.onAnother,
  });
  final String emoji, names;
  final int count;
  final VoidCallback onClose, onAnother;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      spacing: DesignSpace.item,
      children: [
        SizedBox(
          height: 96,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOut,
                builder: (context, t, _) => Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < 10; i++)
                      Transform.translate(
                        offset: Offset(
                          math.cos(i / 10 * math.pi * 2) * 130 * t,
                          math.sin(i / 10 * math.pi * 2) * 90 * t,
                        ),
                        child: Opacity(
                          opacity: 1 - t,
                          child: Transform.scale(
                            scale: .6 + .6 * t,
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: DesignMotion.object,
                curve: Curves.elasticOut,
                builder: (context, t, child) => Transform.rotate(
                  angle: (1 - t) * -.5,
                  child: Transform.scale(scale: t, child: child),
                ),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: DesignColor.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    TmsIcons.check,
                    size: 32,
                    color: DesignColor.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          context.plural(
            'family_task.done',
            count,
            namedArgs: {'names': names},
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            DesignButton(
              context.tr('common.close'),
              secondary: true,
              onPressed: onClose,
            ),
            DesignButton(
              context.tr('family_task.another'),
              icon: TmsIcons.add,
              onPressed: onAnother,
            ),
          ],
        ),
      ],
    ),
  );
}
