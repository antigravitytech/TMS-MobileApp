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

  /// The dashboard shows once its first load is in. Until then the
  /// sign-in loading page ticks through the account, workspaces and home;
  /// data that's already loaded (as after sign-in) shows straight away.
  bool _revealed = false, _built = false;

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
    listenForExpiredSession(context, ref);
    final account = ref.watch(accountSessionProvider);
    final directory = ref.watch(accountWorkspacesProvider);
    if (account == null || (directory.hasError && !directory.hasValue)) {
      return const AccountScreen();
    }
    final workspaces = directory.value;
    final selected = ref.watch(activeLiveWorkspaceProvider);
    if (workspaces != null && selected == null) {
      _built = true;
      // Nothing approved yet: every workspace type waits on this page,
      // whether the user just signed up or signed in.
      return workspaces.isEmpty
          ? const AccountScreen()
          : AwaitingApprovalScreen(workspaces: workspaces);
    }
    final dashboard = selected == null
        ? null
        : ref.watch(liveHomeProvider(selected));
    final loaded =
        dashboard != null && (dashboard.hasValue || dashboard.hasError);
    if (!_revealed) {
      if (loaded && !_built) {
        _revealed = true;
      } else {
        _built = true;
        return SignInLoading(
          name: account.firstName,
          done: workspaces == null
              ? 1
              : loaded
              ? 3
              : 2,
          onDone: () {
            if (mounted) setState(() => _revealed = true);
          },
        );
      }
    }
    final workspace = selected!;
    if (widget.childOnly && workspace.kind != 'family') {
      return _kidUnavailable(context, 'kid_home.child_account_required');
    }
    final page = dashboard!.when(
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
          if (workspace.kind == 'individual') {
            ref.invalidate(profileProvider);
            ref.invalidate(profileStreakHistoryProvider);
          }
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
