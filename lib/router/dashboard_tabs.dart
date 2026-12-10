import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';

const dashboardRouteName = 'dashboard';

String dashboardSectionRouteName(String section) => 'dashboardSection_$section';

class DashboardTabs extends StatefulWidget {
  const DashboardTabs({super.key});

  @override
  State<DashboardTabs> createState() => _DashboardTabsState();
}

class _DashboardTabsState extends State<DashboardTabs>
    with AutoRouteAwareStateMixin<DashboardTabs> {
  final _uncoverVersion = ValueNotifier(0);

  @override
  void didPopNext() {
    _uncoverVersion.value++;
  }

  @override
  void dispose() {
    _uncoverVersion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _DashboardVisibility(
    notifier: _uncoverVersion,
    child: const AutoTabsRouter(homeIndex: 0, duration: Duration.zero),
  );
}

class _DashboardVisibility extends InheritedNotifier<ValueNotifier<int>> {
  const _DashboardVisibility({required super.notifier, required super.child});
}

void selectDashboardTab(BuildContext context, String name) {
  final tabs = TabsRouterScope.of(context)?.controller;
  final index = tabs?.stackData.indexWhere((route) => route.name == name) ?? -1;
  if (tabs != null && index >= 0) {
    tabs.setActiveIndex(index);
  } else {
    context.router.navigate(NamedRoute(name));
  }
}

/// Refreshes an already mounted tab when it is selected or uncovered.
class DashboardTabRefresh extends StatefulWidget {
  const DashboardTabRefresh({
    super.key,
    required this.onReturn,
    required this.child,
  });

  final VoidCallback onReturn;
  final Widget child;

  @override
  State<DashboardTabRefresh> createState() => _DashboardTabRefreshState();
}

class _DashboardTabRefreshState extends State<DashboardTabRefresh> {
  bool? _active;
  int? _uncoverVersion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = TabsRouterScope.of(context, watch: true)?.controller;
    if (tabs == null) return;
    final route = context.routeData;
    final active = tabs.current.name == route.name;
    final version = context
        .dependOnInheritedWidgetOfExactType<_DashboardVisibility>()
        ?.notifier
        ?.value;
    final returning =
        active &&
        (_active == false ||
            (_uncoverVersion != null && _uncoverVersion != version));
    _active = active;
    _uncoverVersion = version;
    if (returning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _active == true) widget.onReturn();
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

bool isActiveDashboardTab(BuildContext context) {
  final tabs = TabsRouterScope.of(context)?.controller;
  return tabs == null || tabs.current.name == context.routeData.name;
}

/// Gives each retained tab its own scroll state and pauses hidden animations.
class DashboardTabPage extends StatefulWidget {
  const DashboardTabPage({super.key, required this.child});

  final Widget child;

  @override
  State<DashboardTabPage> createState() => _DashboardTabPageState();
}

class _DashboardTabPageState extends State<DashboardTabPage> {
  final _scroll = ScrollController();
  final _storage = PageStorageBucket();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = TabsRouterScope.of(context, watch: true)!.controller;
    final active = tabs.current.name == context.routeData.name;
    return HeroMode(
      enabled: active,
      child: TickerMode(
        enabled: active,
        child: PageStorage(
          bucket: _storage,
          child: PrimaryScrollController(
            controller: _scroll,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
