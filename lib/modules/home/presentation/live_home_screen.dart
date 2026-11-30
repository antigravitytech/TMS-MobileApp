part of 'home_screen.dart';

class LiveHomeScreen extends ConsumerStatefulWidget {
  const LiveHomeScreen({super.key, this.childOnly = false});

  final bool childOnly;

  @override
  ConsumerState<LiveHomeScreen> createState() => _LiveHomeState();
}

class _LiveHomeState extends ConsumerState<LiveHomeScreen>
    with AutoRouteAwareStateMixin<LiveHomeScreen> {
  late final Timer _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
        _refresh();
      }
    });
  }

  @override
  void didPopNext() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  void _refresh() {
    if (!mounted ||
        !isActiveDashboardTab(context) ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    final workspace = ref.read(activeLiveWorkspaceProvider);
    if (workspace == null || ref.read(liveHomeProvider(workspace)).isLoading) {
      return;
    }
    ref.invalidate(liveHomeProvider(workspace));
    ref.invalidate(notificationUnreadProvider(workspace.id));
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountSessionProvider);
    final directory = ref.watch(accountWorkspacesProvider);
    if (account == null || (directory.hasError && !directory.hasValue)) {
      return const AccountScreen();
    }
    if (directory.value == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final workspace = ref.watch(activeLiveWorkspaceProvider);
    if (workspace == null) {
      // A new Business workspace awaiting approval waits on "You're all
      // set"; the dashboard opens only once it's approved.
      final pending = directory.value!.any(
        (w) => w.approval == 'pending' && w.kind == 'business',
      );
      return pending ? const BusinessReadyScreen() : const AccountScreen();
    }

    listenForExpiredSession(context, ref);
    if (widget.childOnly && workspace.kind != 'family') {
      return _kidUnavailable(context, 'kid_home.child_account_required');
    }
    final dashboard = ref.watch(liveHomeProvider(workspace));
    final page = dashboard.when(
      skipError: true,
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(workspace.name)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_dashboardError(context, error)),
              TextButton(
                onPressed: () => ref.invalidate(liveHomeProvider(workspace)),
                child: Text(context.tr('workspaces.try_again')),
              ),
              TextButton(
                onPressed: () => TmsRoute.account.open(context),
                child: Text(context.tr('authentication.account')),
              ),
            ],
          ),
        ),
      ),
      data: (dashboard) {
        final data = dashboard.data;
        Future<void> refresh() {
          ref.invalidate(notificationUnreadProvider(workspace.id));
          if (familyHomeRole(data) == FamilyHomeRole.parent) {
            ref.invalidate(familyHomeMembersProvider(workspace.id));
          }
          return ref
              .refresh(liveHomeProvider(workspace).future)
              .then<void>((_) {}, onError: (Object _, StackTrace _) {});
        }

        if (workspace.kind == 'family') {
          switch (familyHomeRole(data)) {
            case FamilyHomeRole.child:
              return LiveKidHome(
                key: ValueKey((workspace.id, account.id)),
                account: account,
                dashboard: dashboard,
              );
            case FamilyHomeRole.parent:
              if (widget.childOnly) {
                return _kidUnavailable(
                  context,
                  'kid_home.child_account_required',
                );
              }
            case null:
              return _kidUnavailable(
                context,
                'kid_home.role_unavailable',
                retry: refresh,
              );
          }
        }

        return workspace.kind == 'business'
            ? _LiveBusinessHome(
                key: ValueKey(workspace.id),
                account: account,
                data: data,
                refresh: refresh,
              )
            : LiveSpaceDashboard(
                key: ValueKey(workspace.id),
                account: account,
                data: data,
                workspace: dashboard.space!,
                refresh: refresh,
              );
      },
    );
    return DashboardTabRefresh(onReturn: _refresh, child: page);
  }

  Widget _kidUnavailable(
    BuildContext context,
    String message, {
    VoidCallback? retry,
  }) => DesignPage(
    title: context.tr(widget.childOnly ? 'kid_home.title' : 'common.home'),
    children: [
      DesignLabel(context.tr(message)),
      if (retry != null)
        DesignButton(context.tr('workspaces.try_again'), onPressed: retry),
      DesignButton(
        context.tr(
          widget.childOnly ? 'family.back_home' : 'authentication.account',
        ),
        onPressed: () => widget.childOnly
            ? TmsRoute.home.reset(context)
            : TmsRoute.account.open(context),
      ),
    ],
  );
}

String _dashboardError(BuildContext context, Object error) =>
    error is AccountFailure
    ? accountErrorMessage(context, error)
    : context.tr('network.errors.unknown');
