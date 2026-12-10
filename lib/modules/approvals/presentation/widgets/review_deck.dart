part of '../approvals_screen.dart';

/// The swipe card for [task], with a hint of the cards behind it, and the
/// Return and Approve buttons.
extension _ReviewDeck on _ApprovalsScreenState {
  List<Widget> _deck(
    BuildContext context,
    TaskItem task,
    int count,
    bool family,
  ) => [
    Center(
      child: DesignLabel(
        context.tr('approvals.swipe_right_to_approve_left_to_return'),
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(
        builder: (context, bounds) => Stack(
          clipBehavior: Clip.none,
          children: [
            if (count > 1)
              Positioned(
                left: 12,
                right: 12,
                bottom: -8,
                height: 60,
                child: DesignCard(
                  color: context.raised,
                  child: const SizedBox.shrink(),
                ),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: outgoing
                  ? null
                  : (_) => _update(() => dragging = true),
              onHorizontalDragUpdate: outgoing
                  ? null
                  : (d) => _update(() => dx += d.delta.dx),
              onHorizontalDragCancel: () {
                if (!outgoing) {
                  _update(() {
                    dragging = false;
                    dx = 0;
                  });
                }
              },
              onHorizontalDragEnd: outgoing
                  ? null
                  : (_) {
                      if (dx > 102) {
                        _decide(task, true);
                      } else if (dx < -102) {
                        _decide(task, false);
                      } else {
                        _update(() {
                          dragging = false;
                          dx = 0;
                        });
                      }
                    },
              child: AnimatedSlide(
                offset: Offset(dx / math.max(bounds.maxWidth, 1), 0),
                duration: dragging
                    ? Duration.zero
                    : DesignMotion.duration(context, DesignMotion.object),
                curve: DesignMotion.curve,
                child: AnimatedRotation(
                  turns: (dx / 2700).clamp(-.095, .095),
                  duration: dragging
                      ? Duration.zero
                      : DesignMotion.duration(context, DesignMotion.object),
                  curve: DesignMotion.curve,
                  child: DesignEntrance(
                    key: ValueKey(task.id),
                    child: _ReviewCard(
                      task: task,
                      showPlace: !family,
                      dx: dx,
                      onOpen: () {
                        ref.read(openedTaskProvider.notifier).open(task);
                        TmsRoute.task.open(context);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    Row(
      spacing: 10,
      children: [
        Expanded(
          child: DesignButton(
            context.tr('common.return'),
            icon: TmsIcons.undo,
            color: const Color(0xfff59562),
            onPressed: outgoing ? null : () => _decide(task, false),
          ),
        ),
        Expanded(
          child: DesignButton(
            context.tr('common.approve'),
            icon: TmsIcons.check,
            color: DesignColor.green,
            onPressed: outgoing ? null : () => _decide(task, true),
          ),
        ),
      ],
    ),
  ];
}
