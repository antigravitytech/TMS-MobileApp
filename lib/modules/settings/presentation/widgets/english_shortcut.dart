import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/popup_tracker.dart';
import '../../../../router/router_config.dart';
import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/english_shortcut_controller.dart';
import '../../domain/app_language.dart';

/// A small tab on the screen edge, shown on every screen while the app isn't
/// in English, that opens Settings › Language. It says "English" in English,
/// so someone who can't read the chosen language can still find their way
/// back. It opens with a label, then shrinks to a globe tab that can be
/// dragged up, down or to the other side.
class EnglishShortcut extends ConsumerStatefulWidget {
  const EnglishShortcut({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<EnglishShortcut> createState() => _EnglishShortcutState();
}

class _EnglishShortcutState extends ConsumerState<EnglishShortcut> {
  /// Screens where the tab would be in the way or pointless.
  static final _hiddenOn = {
    TmsRoute.language.name,
    TmsRoute.splash.name,
    TmsRoute.building.name,
    TmsRoute.oauthCallback.name,
  };

  bool _expanded = false;
  Timer? _collapse;

  /// A label waiting until the tab is on screen, so it isn't spent while
  /// hidden, such as on the Language page where the language was picked.
  Duration? _pending;
  String? _locale, _route;
  DateTime _lastHint = DateTime.fromMillisecondsSinceEpoch(0);
  double? _dragX;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = context.locale.languageCode;
    if (locale != _locale) {
      _locale = locale;
      if (locale != 'en') _pending = const Duration(seconds: 6);
    }
  }

  @override
  void dispose() {
    _collapse?.cancel();
    super.dispose();
  }

  /// Shows the label for a moment, then tucks it back into a tab.
  void _hint(Duration time) {
    _lastHint = DateTime.now();
    _collapse?.cancel();
    if (!_expanded) setState(() => _expanded = true);
    _collapse = Timer(time, () {
      if (mounted) setState(() => _expanded = false);
    });
  }

  /// A new screen shows the label again, at most once a minute.
  void _routeChanged(String route) {
    if (route == _route) return;
    _route = route;
    if (DateTime.now().difference(_lastHint) < const Duration(minutes: 1)) {
      return;
    }
    _pending ??= const Duration(milliseconds: 2800);
  }

  void _showPending(bool visible) {
    final time = _pending;
    if (!visible || time == null) return;
    _pending = null;
    _lastHint = DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hint(time);
    });
  }

  void _open() {
    _collapse?.cancel();
    setState(() => _expanded = false);
    ref.read(routerConfigProvider).pushPath(TmsRoute.language.path);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerConfigProvider);
    final place = ref.watch(englishShortcutProvider);
    final notifier = ref.read(englishShortcutProvider.notifier);
    final english = context.locale.languageCode == 'en';
    return Stack(
      children: [
        widget.child,
        if (!english)
          Positioned.fill(
            child: ListenableBuilder(
              listenable: Listenable.merge([router, PopupTracker.changes]),
              builder: (context, _) {
                final route = router.topRoute.name;
                _routeChanged(route);
                final media = MediaQuery.of(context);
                final visible =
                    !_hiddenOn.contains(route) &&
                    !PopupTracker.showing &&
                    media.viewInsets.bottom == 0;
                _showPending(visible);
                return LayoutBuilder(
                  builder: (context, box) {
                    final top = media.padding.top + 88;
                    // Clear of the system's edge swipe, so dragging the
                    // tab never reads as Back.
                    final gap =
                        (place.right
                            ? media.systemGestureInsets.right
                            : media.systemGestureInsets.left) +
                        8;
                    final band =
                        (box.maxHeight - media.padding.bottom - 170 - top)
                            .clamp(0.0, double.infinity);
                    final dragging = _dragX != null;
                    final duration = DesignMotion.duration(
                      context,
                      DesignMotion.page,
                    );
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: dragging ? Duration.zero : duration,
                          curve: DesignMotion.curve,
                          top: top + band * place.y,
                          right: place.right ? gap : null,
                          left: place.right ? null : gap,
                          child: IgnorePointer(
                            ignoring: !visible,
                            child: AnimatedSlide(
                              duration: duration,
                              curve: DesignMotion.curve,
                              offset: visible
                                  ? Offset.zero
                                  : Offset(place.right ? 1.2 : -1.2, 0),
                              child: AnimatedOpacity(
                                duration: duration,
                                opacity: visible ? 1 : 0,
                                child: Transform.translate(
                                  offset: Offset(_dragX ?? 0, 0),
                                  child: GestureDetector(
                                    onPanStart: (_) => setState(() {
                                      _collapse?.cancel();
                                      _expanded = false;
                                      _dragX = 0;
                                    }),
                                    onPanUpdate: (d) {
                                      setState(
                                        () => _dragX = _dragX! + d.delta.dx,
                                      );
                                      if (band > 0) {
                                        notifier.drag(
                                          place.y + d.delta.dy / band,
                                        );
                                      }
                                    },
                                    onPanEnd: (d) {
                                      final x = d.globalPosition.dx;
                                      setState(() => _dragX = null);
                                      notifier.settle(
                                        right: x > box.maxWidth / 2,
                                      );
                                    },
                                    child: _Tab(
                                      right: place.right,
                                      expanded: _expanded,
                                      onTap: _open,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

/// The floating pill: a globe and "EN", or "English" with a short hint.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.right,
    required this.expanded,
    required this.onTap,
  });
  final bool right, expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(18);
    final english = appLanguages.first.native;
    final duration = DesignMotion.duration(context, DesignMotion.page);
    final label = TextStyle(
      color: context.foreground,
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      decoration: TextDecoration.none,
    );
    return Semantics(
      button: true,
      label: '$english. ${context.tr('language.shortcut_label')}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              DesignColor.purple.withValues(alpha: .14),
              context.panel,
            ),
            borderRadius: shape,
            border: Border.all(
              color: DesignColor.purple.withValues(alpha: .45),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 18,
                spreadRadius: -6,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: shape,
            child: AnimatedSize(
              duration: duration,
              curve: DesignMotion.curve,
              alignment: right ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: expanded ? 12 : 10,
                  vertical: expanded ? 9 : 8,
                ),
                child: expanded
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 9,
                        children: [
                          Icon(
                            TmsIcons.language,
                            size: 19,
                            color: context.lavender,
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(english, style: label),
                              Text(
                                context.tr('language.shortcut_hint'),
                                style: label.copyWith(
                                  color: context.muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            TmsIcons.chevronNext,
                            size: 14,
                            color: context.muted,
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          Icon(
                            TmsIcons.language,
                            size: 18,
                            color: context.lavender,
                          ),
                          Text(
                            appLanguages.first.code.toUpperCase(),
                            style: label.copyWith(
                              fontSize: 10,
                              letterSpacing: .6,
                              color: context.lavender,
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
}
