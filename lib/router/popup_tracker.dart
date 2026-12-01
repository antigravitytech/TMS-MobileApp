import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Watches every navigator for app-wide overlays: it signals each push and
/// pop (the router doesn't always notify on a back-button pop) and tracks
/// open dialogs, sheets and menus so overlays can step aside.
class PopupTracker extends NavigatorObserver {
  static final _routes = <Route<dynamic>>{};
  static bool _scheduled = false;

  /// Ticks after the frame in which any route was pushed or popped.
  static final changes = ValueNotifier<int>(0);

  /// Whether a popup is showing. Routes torn down with their navigator are
  /// no longer active, so they can't leave this stuck on.
  static bool get showing {
    _routes.removeWhere((route) => !route.isActive);
    return _routes.isNotEmpty;
  }

  /// Navigators report changes mid-build, so listeners hear after the frame.
  static void _tick() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      changes.value++;
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _add(Route<dynamic>? route) {
    if (route is PopupRoute) _routes.add(route);
    _tick();
  }

  void _remove(Route<dynamic>? route) {
    _routes.remove(route);
    _tick();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _routes.remove(oldRoute);
    _add(newRoute);
  }
}
