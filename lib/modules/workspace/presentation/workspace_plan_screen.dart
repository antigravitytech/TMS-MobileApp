import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../router/dashboard_tabs.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_space_projection.dart';
import '../../family/application/family_space.dart';
import '../../individual/application/individual_space.dart';
import '../../individual/application/invoice_recovery.dart';
import '../../individual/data/invoice_documents_repository.dart';
import '../../individual/presentation/widgets/invoice_document_recovery_card.dart';
import '../application/workspace_tab_refresh.dart';
import '../application/workspace_writer.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../application/local_workspaces.dart';
import '../application/workspace_preview.dart';
import '../domain/local_workspace.dart';
import '../domain/workspace_kind.dart';
import 'section_screens.dart';
import 'widgets/workspace_picker.dart';
import 'widgets/workspace_dashboard_header.dart';
import '../../individual/presentation/widgets/web_only_sheet.dart';
import 'widgets/workspace_invoice_list.dart';
import 'widgets/workspace_section_rail.dart';
import 'widgets/workspace_record_form.dart';
import 'widgets/workspace_record_widgets.dart';
import 'widgets/workspace_ui.dart';
import '../../../shared/design/tms_icons.dart';

part 'widgets/workspace_plan_actions.dart';

class WorkspacePlanScreen extends ConsumerWidget {
  const WorkspacePlanScreen({super.key, this.dashboardSection, this.params});

  final WorkspaceSection? dashboardSection;

  /// The route's query (section, status, item), captured when the page was
  /// created. auto_route shares query params across the stack and clears
  /// them on every push and pop, so the live route data can't be trusted
  /// once another route has been opened on top.
  final Parameters? params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = _buildPage(context, ref);
    final section = dashboardSection;
    if (section == null) return page;
    return DashboardTabRefresh(
      child: page,
      onReturn: () => ref.read(refreshWorkspaceTabProvider)(section),
    );
  }

  Parameters _query(BuildContext context) =>
      params ?? context.routeData.queryParams;

  Widget _buildPage(BuildContext context, WidgetRef ref) {
    final live = ref.watch(environmentProvider).isLive;
    final directory = live ? null : ref.watch(localWorkspacesProvider);
    final liveSpace = ref.watch(activeLiveWorkspaceProvider);
    final shell = live && liveSpace != null
        ? liveWorkspaceShell(liveSpace)
        : null;
    final query =
        dashboardSection?.name ?? _query(context).getString('section', '');
    final base = live ? shell : directory?.asData?.value.active;
    final options = base?.kind.sections ?? const <WorkspaceSection>[];
    final requested = options
        .where((section) => section.name == query)
        .firstOrNull;
    final initial = query.isEmpty || !live
        ? requested ?? options.firstOrNull
        : requested;
    if (base != null &&
        (initial == null ||
            (live &&
                !(liveWorkspaceSections[base.kind]?.contains(initial) ??
                    false)))) {
      return DesignPage(
        title: context.tr('workspaces.plan'),
        children: [DesignLabel(context.tr('workspaces.section_unavailable'))],
      );
    }
    final usesSpace =
        shell?.kind == WorkspaceKind.individual &&
        initial == WorkspaceSection.invoices;
    // Family errands and gate visitors render the family hub.
    final usesHub =
        shell?.kind == WorkspaceKind.family &&
        (initial == WorkspaceSection.errands ||
            initial == WorkspaceSection.visitors);
    final space = usesSpace
        ? ref.watch(individualSpaceProvider(shell!.id))
        : usesHub
        ? ref.watch(familySpaceProvider(shell!.id)).whenData((hub) => hub.space)
        : null;
    if (space != null && !space.hasValue) {
      return DesignPage(
        title: context.tr('workspaces.plan'),
        children: [
          if (space.hasError)
            DesignButton(
              context.tr('workspaces.try_again'),
              onPressed: () => ref.invalidate(
                usesHub
                    ? familySpaceProvider(shell!.id)
                    : individualSpaceProvider(shell!.id),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    final workspace = space?.value ?? base;
    if (workspace == null || initial == null) {
      return DesignPage(
        title: context.tr('workspaces.plan'),
        children: [
          if (directory?.isLoading == true)
            const Center(child: CircularProgressIndicator())
          else if (live)
            DesignButton(
              context.tr('authentication.account'),
              onPressed: () => TmsRoute.account.open(context),
            )
          else
            DesignButton(
              context.tr('more.switch_workspace'),
              onPressed: () => showWorkspacePicker(
                context,
                ref,
                ref.read(workspacePreviewProvider).workspace,
                returnHome: true,
              ),
            ),
        ],
      );
    }
    // Live family visitors are the gate visitor, not guest passes.
    final dedicated = usesHub
        ? null
        : sectionScreen(
            workspace,
            initial,
            mode: _query(context).getString('mode', ''),
          );
    if (dedicated != null) {
      return KeyedSubtree(key: ValueKey(workspace.id), child: dedicated);
    }
    final initialFilter =
        initial.view == WorkspaceView.review &&
            _query(context).getString('status', '') ==
                WorkspaceStatus.submitted.name
        ? WorkspaceStatus.submitted
        : null;
    final itemId = _query(context).getString('item', '');
    return _WorkspaceSections(
      itemId: itemId,
      key: ValueKey((workspace.id, query, initialFilter, itemId)),
      workspace: workspace,
      initial: initial,
      initialFilter: initialFilter,
    );
  }
}

class _WorkspaceSections extends ConsumerStatefulWidget {
  const _WorkspaceSections({
    super.key,
    required this.workspace,
    required this.initial,
    required this.initialFilter,
    required this.itemId,
  });

  final LocalWorkspace workspace;
  final WorkspaceSection initial;
  final WorkspaceStatus? initialFilter;
  final String itemId;

  @override
  ConsumerState<_WorkspaceSections> createState() => _WorkspaceSectionsState();
}

class _WorkspaceSectionsState extends _WorkspacePlanActions {
  @override
  Widget build(BuildContext context) {
    final items = workspace.items(section).toList();
    if (section.view == WorkspaceView.schedule) {
      items.sort((a, b) => a.date!.compareTo(b.date!));
    }
    final term = search.text.trim().toLowerCase();
    final visible = items
        .where(
          (r) =>
              (filter == null || r.status == filter) &&
              (term.isEmpty ||
                  [
                    r.title,
                    r.group,
                    r.person,
                    r.notes,
                    ...r.fields.values,
                  ].any((v) => v.toLowerCase().contains(term))),
        )
        .toList();
    final filters = switch (section.view) {
      WorkspaceView.review => const [
        WorkspaceStatus.todo,
        WorkspaceStatus.submitted,
        WorkspaceStatus.returned,
        WorkspaceStatus.done,
      ],
      WorkspaceView.people when section.tracksPeopleStatus =>
        section.peopleStatuses,
      WorkspaceView.checklist => [
        WorkspaceStatus.todo,
        if (section.tracksProgress) WorkspaceStatus.inProgress,
        WorkspaceStatus.done,
      ],
      _ => <WorkspaceStatus>[],
    };

    if (section == WorkspaceSection.invoices) {
      final pending = _liveSpace
          ? ref.watch(invoiceRecoveryProvider(workspace.id)).value
          : null;
      return WorkspaceInvoiceList(
        workspace: workspace,
        records: items,
        navigation: WorkspaceNavigation(
          kind: workspace.kind,
          active: TmsRoute.workspacePlan,
          section: section,
        ),
        create: () => workspace.kind == WorkspaceKind.individual
            ? showInvoicesOnWeb(context)
            : edit(section),
        open: showRecord,
        payment: recordPayment,
        pendingDocumentIds: pending?.keys.toSet() ?? const {},
      );
    }
    final special = WorkspaceKind.specials.contains(workspace.kind);
    return DesignPage(
      title: special
          ? workspaceName(context, workspace)
          : section.label(context),
      subtitle: special
          ? workspace.kind.label(context)
          : workspaceName(context, workspace),
      tab: TmsRoute.workspacePlan,
      navigation: WorkspaceNavigation(
        kind: workspace.kind,
        active: special ? TmsRoute.home : TmsRoute.workspacePlan,
        section: section,
      ),
      actions: [
        if (items.isNotEmpty)
          IconButton(
            tooltip: context.tr('common.search'),
            icon: Icon(searching ? TmsIcons.close : TmsIcons.search),
            onPressed: () => setState(() {
              searching = !searching;
              search.clear();
            }),
          ),
        if (items.isNotEmpty)
          DesignIcon(
            icon: TmsIcons.add,
            label: section.addLabel(context),
            onPressed: () => edit(section),
          ),
      ],
      children: [
        if (special)
          WorkspaceOverviewRail(
            workspace: workspace,
            section: section,
            select: selectSection,
          ),
        if (searching)
          DesignField(
            label: context.tr('common.search'),
            controller: search,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
        if (items.isNotEmpty && filters.isNotEmpty)
          DesignChoices(
            items: [
              context.tr('common.all'),
              for (final value in filters) section.statusLabel(context, value),
            ],
            selected: filter == null ? 0 : filters.indexOf(filter!) + 1,
            onChanged: (index) =>
                setState(() => filter = index == 0 ? null : filters[index - 1]),
          ),
        if (visible.isEmpty)
          DesignEmpty(
            context.tr('workspaces.no_records'),
            filter == null && term.isEmpty
                ? context.tr('workspaces.sections.${section.name}.empty')
                : context.tr('workspaces.no_matching_records'),
            icon: section.icon,
          ),
        if (items.isEmpty)
          DesignButton(
            section.addLabel(context),
            icon: TmsIcons.add,
            onPressed: () => edit(section),
          ),
        if (visible.isNotEmpty)
          WorkspaceContentTransition(
            identity: (workspace.id, section, filter),
            child: DesignSection(
              children: [
                for (final item in visible)
                  DesignTile(
                    key: ValueKey(item.id),
                    title: item.title,
                    icon: section.icon,
                    color: workspace.kind.ink(context),
                    subtitle: workspaceRecordSubtitle(context, item),
                    onTap: () => showRecord(item),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
