import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit_visuals.dart' show KitList;
import '../../alumni/domain/alumni_board.dart';
import '../../alumni/application/alumni_controller.dart';
import '../../alumni/data/alumni_dues_repository.dart';
import '../../alumni/presentation/live_alumni_dues_screen.dart';
import '../../alumni/presentation/widgets/alumni_money.dart';
import '../../authentication/domain/account.dart';
import '../../church/application/church_controller.dart';
import '../../church/presentation/widgets/church_overview.dart';
import '../../church/presentation/widgets/church_quick_add.dart';
import '../../club/application/club_controller.dart';
import '../../club/presentation/widgets/club_quick_add.dart';
import '../../club/presentation/widgets/live_club_overview.dart';
import '../../committee/application/committee_controller.dart';
import '../../committee/presentation/widgets/committee_quick_add.dart';
import '../../committee/presentation/widgets/live_committee_overview.dart';
import '../../estate/data/estate_space_repository.dart';
import '../../estate/presentation/live_estate_screen.dart';
import '../../estate/application/estate_controller.dart';
import '../../estate/presentation/widgets/live_estate_overview.dart';
import '../../event/application/event_controller.dart';
import '../../event/presentation/live_event_screen.dart';
import '../../event/presentation/widgets/live_event_overview.dart';
import '../../family/presentation/live_family_overview.dart';
import '../../family/presentation/widgets/live_family_quick_add.dart';
import '../../individual/application/gigs_controller.dart' show gigToWatch;
import '../../individual/presentation/widgets/individual_gig_watch.dart';
import '../../individual/presentation/widgets/individual_home_parts.dart';
import '../../individual/presentation/widgets/individual_home_widgets.dart';
import '../../individual/presentation/widgets/individual_rhythm.dart';
import '../../individual/presentation/widgets/live_individual_quick_add.dart';
import '../../individual/presentation/widgets/live_quick_task_entry.dart';
import '../../notifications/presentation/widgets/live_notification_bell.dart';
import '../../projects/presentation/widgets/project_invite_card.dart';
import '../../specials/presentation/special_home_shell.dart';
import '../../specials/presentation/widgets/special_live_workers.dart';
import '../../tasks/domain/task.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../data/live_home_repository.dart';
import '../data/live_space_projection.dart';

part 'widgets/live_personal_overview.dart';

class LiveSpaceDashboard extends StatefulWidget {
  const LiveSpaceDashboard({
    super.key,
    required this.account,
    required this.data,
    required this.refresh,
    required this.workspace,
  });

  final Account account;
  final LocalWorkspace workspace;
  final LiveHomeData data;
  final Future<void> Function() refresh;

  @override
  State<LiveSpaceDashboard> createState() => _LiveSpaceDashboardState();
}

class _LiveSpaceDashboardState extends State<LiveSpaceDashboard> {
  WorkspaceSection? _selected;
  final _createdTasks = <TaskItem>[];

  void _select(WorkspaceSection? section) =>
      setState(() => _selected = section);

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final individual = workspace.kind == WorkspaceKind.individual;
    final family = workspace.kind == WorkspaceKind.family;
    final committee = workspace.kind == WorkspaceKind.committee;
    final club = workspace.kind == WorkspaceKind.club;
    final alumni = workspace.kind == WorkspaceKind.alumni;
    final estate = workspace.kind == WorkspaceKind.estate;
    final church = workspace.kind == WorkspaceKind.church;
    final event = workspace.kind == WorkspaceKind.event;
    final withNav =
        individual ||
        family ||
        alumni ||
        church ||
        estate ||
        event ||
        committee ||
        club;
    final liveTabsOnly =
        committee || club || alumni || estate || church || event;
    final available = liveWorkspaceSections[workspace.kind] ?? const {};
    final sections = {
      // Family Tasks sits right after Overview.
      if (family) WorkspaceSection.tasks,
      ...workspace.kind.sections.where(
        (section) => !liveTabsOnly || available.contains(section),
      ),
      ...workspace.records
          .map((record) => record.section)
          .where((section) => !liveTabsOnly || available.contains(section)),
    };
    if (family) sections.removeAll(WorkspaceKind.familyNavSections);

    return SpecialHomeShell<WorkspaceSection?>(
      workspace: workspace,
      logoColor: switch (workspace.kind) {
        WorkspaceKind.individual => individualHeaderColor,
        WorkspaceKind.family => DesignColor.teal,
        _ => DesignColor.purple,
      },
      caption: individual
          ? DateFormat.MMMMEEEEd(
              context.locale.toString(),
            ).format(DateTime.now())
          : null,
      // Every live workspace but Business opens the profile from the logo
      // and name, so search takes the profile's spot.
      profileAction: withNav ? const SpecialSearchButton() : null,
      onIdentityTap: withNav ? () => TmsRoute.profile.open(context) : null,
      openAccount: individual ? null : () => TmsRoute.profile.open(context),
      navigation: withNav
          ? WorkspaceNavigation(kind: workspace.kind, active: TmsRoute.home)
          : null,
      quickAdd: individual
          ? LiveIndividualQuickAdd(workspaceId: workspace.id)
          : family
          ? const LiveFamilyQuickAdd()
          : committee
          ? CommitteeQuickAdd(workspaceId: workspace.id)
          : club
          ? ClubQuickAdd(workspaceId: workspace.id)
          : alumni
          ? AlumniDuesQuickAdd(workspaceId: workspace.id)
          : estate
          ? EstateQuickAdd(workspaceId: workspace.id)
          : event
          ? const EventQuickAdd()
          : church
          ? ChurchQuickAdd(workspaceId: workspace.id)
          : null,
      notificationBell: LiveNotificationBell(workspaceId: workspace.id),
      tabs: individual ? const [] : [null, ...sections],
      selected: _selected,
      label: (section) => section == null
          ? context.tr('home.live_overview')
          : context.tr('workspaces.sections.${section.name}.title'),
      onTab: (section) {
        if (family && section == WorkspaceSection.tasks) {
          TmsRoute.tasks.open(context);
        } else if (section != null && available.contains(section)) {
          section.open(context);
        } else {
          _select(section);
        }
      },
      body: Column(
        children: [
          if (widget.data.failed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: DesignLabel(context.tr('home.live_partial')),
            ),
          const ProjectInvites(padding: EdgeInsets.fromLTRB(20, 8, 20, 0)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.refresh,
              child: _selected == null
                  ? _overview(workspace)
                  : _LiveRecords(workspace.items(_selected!).toList()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overview(LocalWorkspace workspace) {
    final now = DateTime.now();
    void selectTab(Enum tab) {
      final name = switch (tab.name) {
        'prayer' => 'prayers',
        final name => name,
      };
      final section = workspace.kind.sections
          .where((section) => section.name == name)
          .firstOrNull;
      if (section == null) return;
      if (liveWorkspaceSections[workspace.kind]?.contains(section) == true) {
        section.open(context);
      } else {
        _select(section);
      }
    }

    return switch (workspace.kind) {
      WorkspaceKind.church => LiveChurchOverview(
        fallback: ChurchView(workspace, now),
        onTab: selectTab,
        workers: SpecialLiveWorkers(
          data: widget.data,
          title: 'church.live.workers',
        ),
      ),
      WorkspaceKind.alumni => AlumniOverview(
        view: AlumniView(
          workspace,
          now,
          duesTarget: alumniDuesTarget(widget.data),
        ),
        onTab: selectTab,
        board: parseAlumniBoard(alumniBoardModule(widget.data)),
        workers: SpecialLiveWorkers(
          data: widget.data,
          title: 'alumni.live.workers',
        ),
      ),
      WorkspaceKind.estate => LiveEstateOverview(
        view: EstateView(
          workspace,
          now,
          levyTarget: estateLevyTarget(widget.data),
        ),
        data: widget.data,
        onTab: selectTab,
      ),
      WorkspaceKind.event => LiveEventOverview(
        view: EventView(workspace, now, live: true),
        data: widget.data,
        onTab: selectTab,
      ),
      WorkspaceKind.committee => LiveCommitteeOverview(
        view: CommitteeView(workspace, now),
        data: widget.data,
        onTab: selectTab,
      ),
      WorkspaceKind.club => LiveClubOverview(
        view: ClubView(workspace, now),
        data: widget.data,
        onTab: selectTab,
      ),
      WorkspaceKind.family => LiveFamilyOverview(
        workspace: workspace,
        account: widget.account,
        data: widget.data,
      ),
      _ => _LivePersonalOverview(
        workspace: workspace,
        account: widget.account,
        onSelect: workspace.kind == WorkspaceKind.individual
            ? (section) => section.open(context)
            : _select,
        createdTasks: _createdTasks,
        onCreated: (task) => setState(() => _createdTasks.insert(0, task)),
      ),
    };
  }
}

class _LiveRecords extends StatelessWidget {
  const _LiveRecords(this.records);

  final List<WorkspaceRecord> records;

  @override
  Widget build(BuildContext context) => ListView.separated(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(20, 20, 20, DesignSpace.fabClearance),
    itemCount: records.isEmpty ? 1 : records.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (context, index) => records.isEmpty
        ? DesignLabel(context.tr('home.live_empty'))
        : _LiveRecordCard(records[index]),
  );
}

class _LiveRecordCard extends StatelessWidget {
  const _LiveRecordCard(this.record);

  final WorkspaceRecord record;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(record.title, style: Theme.of(context).textTheme.titleMedium),
          if (record.person.isNotEmpty) DesignLabel(record.person),
          if (record.date case final date?)
            DesignLabel(DateFormat.yMMMd(locale).format(date)),
          if (record.notes.isNotEmpty) DesignLabel(record.notes),
          if (record.amount > 0)
            Text(
              NumberFormat.simpleCurrency(
                locale: locale,
                name: 'NGN',
              ).format(record.amount / 100),
            ),
          for (final option in record.options) DesignLabel(option),
        ],
      ),
    );
  }
}
