part of '../workspace_plan_screen.dart';

abstract class _WorkspacePlanActions extends ConsumerState<_WorkspaceSections> {
  late WorkspaceSection section = widget.initial;
  late WorkspaceStatus? filter = widget.initialFilter;

  @override
  void initState() {
    super.initState();
    final item = workspace
        .items(section)
        .where((r) => r.id == widget.itemId)
        .firstOrNull;
    if (item != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showRecord(item);
      });
    }
  }

  final search = TextEditingController();
  bool searching = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void selectSection(WorkspaceSection next) {
    if (section == next) return;
    setState(() {
      section = next;
      filter = null;
      searching = false;
      search.clear();
    });
  }

  Future<void> redeem(WorkspaceRecord reward) async {
    final people = {
      for (final item in workspace.records)
        if (item.section.view == WorkspaceView.review && item.person.isNotEmpty)
          item.person,
      for (final item in workspace.items(WorkspaceSection.household))
        item.title,
    };
    final person = await designSheet<String>(
      context,
      title: context.tr('workspaces.redeem'),
      builder: (context) => Column(
        children: [
          if (people.isEmpty) DesignLabel(context.tr('workspaces.earn_points')),
          for (final name in people)
            ListTile(
              title: Text(name),
              subtitle: Text(
                context.plural(
                  'workspaces.points',
                  workspace.availablePoints(name),
                  name: 'count',
                ),
              ),
              enabled: workspace.availablePoints(name) >= reward.points,
              onTap: () => Navigator.pop(context, name),
            ),
        ],
      ),
    );
    if (mounted && person != null) {
      await saveWorkspaceChange(
        context,
        () => directory.redeemReward(workspace.id, reward.id, person),
      );
    }
  }

  LocalWorkspace get workspace => widget.workspace;
  LocalWorkspaces get directory => ref.read(localWorkspacesProvider.notifier);

  /// Live Individual workspaces save through their API controller.
  bool get _liveSpace =>
      ref.read(environmentProvider).isLive &&
      workspace.kind == WorkspaceKind.individual;

  /// Live Family workspaces save errands and gate visitors through the
  /// family hub.
  bool get _liveFamily =>
      ref.read(environmentProvider).isLive &&
      workspace.kind == WorkspaceKind.family;

  WorkspaceWriter get writer => _liveSpace
      ? ref.read(individualSpaceProvider(workspace.id).notifier)
      : _liveFamily
      ? ref.read(familySpaceProvider(workspace.id).notifier)
      : directory;

  Future<void> edit(WorkspaceSection section, [WorkspaceRecord? record]) async {
    // A live invoice's lines are in its document; load them before editing
    // so saving doesn't drop them.
    if (_liveSpace && record != null && section == WorkspaceSection.invoices) {
      try {
        record = await ref
            .read(invoiceDocumentsRepositoryProvider)
            .open(workspace.id, record);
      } catch (_) {
        if (mounted) designToast(context, context.tr('workspaces.try_again'));
        return;
      }
      if (!mounted) return;
    }
    final changed = await editWorkspaceRecord(
      context,
      workspace,
      section,
      record: record,
    );
    if (!mounted || changed == null) return;
    await saveWorkspaceChange(
      context,
      () => writer.saveRecord(
        workspace.id,
        changed.record,
        alsoAssignTo: changed.others,
      ),
    );
  }

  Future<void> update(
    WorkspaceRecord item,
    WorkspaceRecord Function(WorkspaceRecord) change,
  ) => saveWorkspaceChange(
    context,
    () => writer.updateRecord(workspace.id, item.id, change),
  );

  Future<void> recordPayment(WorkspaceRecord item) async {
    final amount = await designSheet<int>(
      context,
      title: context.tr('workspaces.record_payment'),
      builder: (_) => WorkspacePaymentForm(outstanding: item.outstanding),
    );
    if (!mounted || amount == null) return;
    await saveWorkspaceChange(
      context,
      () => writer.recordPayment(workspace.id, item.id, amount),
    );
  }

  Future<void> remove(WorkspaceRecord item) async {
    final confirmed = await designSheet<bool>(
      context,
      title: context.tr('workspaces.remove_record'),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(
            context.tr(
              'workspaces.remove_prompt',
              namedArgs: {'title': item.title},
            ),
          ),
          DesignButton(
            context.tr('workspaces.remove'),
            color: DesignColor.rose,
            onPressed: () => Navigator.pop(context, true),
          ),
          DesignButton(
            context.tr('workspaces.cancel'),
            secondary: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await saveWorkspaceChange(
        context,
        () => writer.removeRecord(workspace.id, item.id),
      );
    }
  }

  Future<void> showRecord(WorkspaceRecord item) async {
    final action = await designSheet<WorkspaceRecordAction>(
      context,
      title: item.title,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final records = _liveSpace
              ? ref.watch(individualSpaceProvider(workspace.id)).value?.records
              : _liveFamily
              ? ref
                    .watch(familySpaceProvider(workspace.id))
                    .value
                    ?.space
                    .records
              : ref
                    .watch(localWorkspacesProvider)
                    .asData
                    ?.value
                    .active
                    ?.records;
          final current = records?.where((r) => r.id == item.id).firstOrNull;
          if (current == null) return const SizedBox.shrink();
          final pending =
              _liveSpace && current.section == WorkspaceSection.invoices
              ? ref.watch(invoiceRecoveryProvider(workspace.id)).value
              : null;
          final draft = pending?[item.id];
          return WorkspaceRecordDetails(
            workspaceId: workspace.id,
            record: current,
            documentRecovery: draft == null
                ? null
                : InvoiceDocumentRecoveryCard(
                    workspaceId: workspace.id,
                    record: draft,
                  ),
            onAction: (action) => Navigator.pop(context, action),
            onTodo: (name) => update(
              current,
              (r) => r.copyWith(
                todos: {...r.todos, name: !(r.todos[name] ?? false)},
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case WorkspaceRecordAction.edit:
        await edit(item.section, item);
      case WorkspaceRecordAction.remove:
        await remove(item);
      case WorkspaceRecordAction.pay:
        await recordPayment(item);
      case WorkspaceRecordAction.complete:
        await update(
          item,
          (current) => current.copyWith(
            status: switch (current.status) {
              WorkspaceStatus.done => WorkspaceStatus.todo,
              WorkspaceStatus.submitted => WorkspaceStatus.done,
              _ =>
                current.requiresReview
                    ? WorkspaceStatus.submitted
                    : WorkspaceStatus.done,
            },
          ),
        );
      case WorkspaceRecordAction.returnForChanges:
        await update(
          item,
          (current) => current.copyWith(status: WorkspaceStatus.returned),
        );
      case WorkspaceRecordAction.allowVisitor:
      case WorkspaceRecordAction.waitVisitor:
        await update(
          item,
          (r) => r.copyWith(
            status: action == WorkspaceRecordAction.allowVisitor
                ? WorkspaceStatus.confirmed
                : WorkspaceStatus.declined,
          ),
        );
      case WorkspaceRecordAction.startProgramme:
        await saveWorkspaceChange(
          context,
          () => directory.startProgrammeItem(workspace.id, item.id),
        );
      case WorkspaceRecordAction.redeem:
        await redeem(item);
      case WorkspaceRecordAction.flag:
        await update(
          item,
          (current) => current.copyWith(
            flagged: !current.flagged,
            status: current.section == WorkspaceSection.errands
                ? WorkspaceStatus.done
                : null,
          ),
        );
    }
  }
}
