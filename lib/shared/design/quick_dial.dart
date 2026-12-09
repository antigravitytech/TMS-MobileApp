import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design_tokens.dart';
import 'quick_dial_overlay.dart';
import 'tms_icons.dart';

export 'quick_dial_overlay.dart' show QuickDialItem;

/// Floating add button that opens an animated quick-add dial.
///
/// The button breathes while idle, tilts when pressed, and hands its
/// on-screen position to the dial so the actions burst out of it.
class QuickDialFab<T> extends StatefulWidget {
  const QuickDialFab({
    super.key,
    required this.tooltip,
    required this.closeLabel,
    required this.eyebrow,
    required this.title,
    required this.items,
    required this.onSelected,
  });
  final String tooltip, closeLabel, eyebrow, title;
  final List<QuickDialItem<T>> Function(BuildContext context) items;
  final ValueChanged<T> onSelected;

  @override
  State<QuickDialFab<T>> createState() => _QuickDialFabState<T>();
}

class _QuickDialFabState<T> extends State<QuickDialFab<T>>
    with SingleTickerProviderStateMixin {
  late final _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  bool _pressed = false, _open = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breathe.stop();
    } else if (!_breathe.isAnimating && !_open && _breathe.value == 0) {
      _breathe.repeat(count: 4);
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  Future<void> _openDial() async {
    final box = context.findRenderObject()! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    HapticFeedback.mediumImpact();
    setState(() => _open = true);
    _breathe.stop();
    final value = await Navigator.of(context, rootNavigator: true).push<T>(
      QuickDialRoute<T>(
        fabRect: rect,
        eyebrow: widget.eyebrow,
        title: widget.title,
        closeLabel: widget.closeLabel,
        items: widget.items(context),
        duration: DesignMotion.duration(
          context,
          const Duration(milliseconds: 760),
        ),
        reverseDuration: DesignMotion.duration(
          context,
          const Duration(milliseconds: 380),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (!MediaQuery.disableAnimationsOf(context)) _breathe.repeat(count: 4);
    if (value != null) widget.onSelected(value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: _open,
    label: widget.tooltip,
    child: Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: _openDial,
        child: AnimatedScale(
          scale: _pressed ? .9 : 1,
          duration: DesignMotion.fast,
          curve: quickDialSpring,
          child: AnimatedRotation(
            turns: _pressed ? .25 : 0,
            duration: DesignMotion.fast,
            curve: quickDialSpring,
            child: SizedBox.square(
              dimension: 60,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (!_open)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _breathe,
                        builder: (_, _) {
                          // breathe: scale 1→1.12, opacity .55→0 and back.
                          final t = 1 - (2 * _breathe.value - 1).abs();
                          return Transform.scale(
                            scale: 1 + .12 * t,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  width: 2,
                                  color: DesignColor.purple.withValues(
                                    alpha: .55 * (1 - t),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: DesignColor.purple,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0x55ffffff),
                          width: .5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xb09184d9),
                            offset: Offset(0, 14),
                            blurRadius: 30,
                            spreadRadius: -6,
                          ),
                        ],
                      ),
                      child: const Icon(
                        TmsIcons.add,
                        size: 26,
                        color: DesignColor.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
