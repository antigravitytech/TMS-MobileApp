import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart';
import '../../home/application/live_home.dart';
import '../application/kid_home_actions.dart';
import '../data/kid_home_data.dart';
import 'widgets/kid_home_cards.dart';
import 'widgets/kid_home_widgets.dart';

class LiveKidHome extends ConsumerStatefulWidget {
  const LiveKidHome({
    super.key,
    required this.account,
    required this.dashboard,
  });

  final Account account;
  final LiveDashboard dashboard;

  @override
  ConsumerState<LiveKidHome> createState() => _LiveKidHomeState();
}

class _LiveKidHomeState extends ConsumerState<LiveKidHome> {
  final _scroll = ScrollController();
  final _chores = GlobalKey();
  final _school = GlobalKey();

  static const _choresTab = 'workspaces.sections.chores.title';
  static const _schoolTab = 'workspaces.sections.school.title';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save(Future<void> Function() call) async {
    try {
      await call();
    } on AccountFailure catch (error) {
      if (mounted) designToast(context, accountErrorMessage(context, error));
    }
  }

  void _select(DesignTab tab) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : DesignMotion.object;
    if (tab.$1 == TmsRoute.home) {
      if (duration == Duration.zero) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(0, duration: duration, curve: DesignMotion.curve);
      }
      return;
    }
    if (tab.$1 == TmsRoute.chat) {
      tab.$1.open(context);
      return;
    }
    final anchor = tab.$2 == _choresTab ? _chores : _school;
    if (anchor.currentContext case final target?) {
      Scrollable.ensureVisible(
        target,
        duration: duration,
        curve: DesignMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final workspace = widget.dashboard.data.workspace;
    final data = KidHomeData.fromDashboard(
      widget.dashboard.data,
      widget.dashboard.space,
      account.id,
    );
    final scope = (workspace: workspace, userId: account.id);
    final busy =
        ref.watch(kidHomeActionsProvider(scope)) ||
        ref.watch(liveHomeProvider(workspace)).isLoading;
    final actions = ref.read(kidHomeActionsProvider(scope).notifier);
    final name = account.firstName.trim();
    final (_, color) = kitPerson('${account.firstName} ${account.lastName}');
    final initials = [account.firstName.trim(), account.lastName.trim()]
        .where((part) => part.isNotEmpty)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    final number = NumberFormat.decimalPattern(context.locale.toString());
    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: DesignTabs(
        active: TmsRoute.home,
        items: const [
          (TmsRoute.home, 'common.home', TmsIcons.home, 0),
          (TmsRoute.workspacePlan, _choresTab, TmsIcons.checkSquare, 0),
          (TmsRoute.workspacePlan, _schoolTab, TmsIcons.school, 0),
          (TmsRoute.chat, 'common.chat', TmsIcons.chat, 0),
        ],
        onSelect: _select,
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    spacing: 10,
                    children: [
                      DesignAvatar(
                        initials.isEmpty ? '?' : initials,
                        size: 44,
                        color: color,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat.MMMMEEEEd(
                                context.locale.toString(),
                              ).format(DateTime.now()),
                              style: TextStyle(
                                fontSize: 12,
                                color: context.muted,
                              ),
                            ),
                            Text(
                              name.isEmpty
                                  ? context.tr('kid_home.greeting')
                                  : context.tr(
                                      'family.hi',
                                      namedArgs: {'name': name},
                                    ),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DesignIcon(
                        icon: TmsIcons.person,
                        label: context.tr('authentication.account'),
                        onPressed: () => TmsRoute.account.open(context),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => busy
                        ? Future.value()
                        : ref
                              .refresh(liveHomeProvider(workspace).future)
                              .then<void>(
                                (_) {},
                                onError: (Object _, StackTrace _) {},
                              ),
                    child: SingleChildScrollView(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (data.points case final points?)
                            DesignEntrance(
                              child: KidHero(
                                points: points,
                                next: data.nextReward,
                              ),
                            )
                          else
                            DesignLabel(
                              context.tr('kid_home.points_unavailable'),
                            ),
                          if (data.hasUnavailableSection)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: busy
                                    ? null
                                    : () => ref.invalidate(
                                        liveHomeProvider(workspace),
                                      ),
                                child: Text(context.tr('workspaces.try_again')),
                              ),
                            ),
                          _KidSectionHeading(
                            key: _chores,
                            title: context.tr('kid_home.chores'),
                            trailing: data.chores == null
                                ? null
                                : context.tr(
                                    'family.left',
                                    namedArgs: {
                                      'n': number.format(data.choresLeft),
                                    },
                                  ),
                          ),
                          if (data.chores case final chores?) ...[
                            if (chores.isEmpty)
                              DesignLabel(context.tr('kid_home.no_chores')),
                            for (final chore in chores)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: KidChoreCard(
                                  key: ValueKey(chore.id),
                                  chore: chore,
                                  onTap: busy
                                      ? null
                                      : () => _save(
                                          () => actions.toggleChore(chore.id),
                                        ),
                                ),
                              ),
                          ] else
                            DesignLabel(
                              context.tr('kid_home.section_unavailable'),
                            ),
                          _KidSectionHeading(
                            key: _school,
                            title: context.tr('kid_home.school'),
                          ),
                          if (data.school case final school?) ...[
                            if (school.isEmpty)
                              DesignLabel(context.tr('kid_home.no_school')),
                            for (final item in school)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: LiveKidSchoolCard(
                                  key: ValueKey(item.id),
                                  item: item,
                                  onDone: busy
                                      ? null
                                      : () => _save(
                                          () => actions.finishSchool(item.id),
                                        ),
                                ),
                              ),
                          ] else
                            DesignLabel(
                              context.tr('kid_home.section_unavailable'),
                            ),
                          _KidSectionHeading(
                            title: context.tr(
                              'workspaces.sections.rewards.title',
                            ),
                          ),
                          if (data.rewards case final rewards?
                              when data.points != null) ...[
                            if (rewards.isEmpty)
                              DesignLabel(context.tr('kid_home.no_rewards')),
                            for (final reward in rewards)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: KidRewardRow(
                                  reward: reward,
                                  points: data.points!,
                                ),
                              ),
                          ] else
                            DesignLabel(
                              context.tr('kid_home.section_unavailable'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KidSectionHeading extends StatelessWidget {
  const _KidSectionHeading({super.key, required this.title, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 12),
    child: Row(
      children: [
        Expanded(child: DesignTitle(title)),
        if (trailing case final label?)
          Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
      ],
    ),
  );
}
