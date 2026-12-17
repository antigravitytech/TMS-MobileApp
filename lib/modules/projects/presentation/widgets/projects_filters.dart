import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_option_sheet.dart';
import '../../../../shared/widgets/tms_search_field.dart';
import '../../../teams/application/teams_controller.dart';
import '../../application/project_members_controller.dart';
import '../../application/projects_controller.dart';
import '../../domain/project.dart';
import 'project_ui.dart';

/// Search, whose projects, filters and order, above the projects.
class ProjectsFilters extends ConsumerWidget {
  const ProjectsFilters({super.key, required this.simple});

  /// Only search and order: churches don't filter their programmes.
  final bool simple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(projectListViewProvider);
    final n = ref.read(projectListViewProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        TmsSearchField(
          // Clearing the filters from outside empties the box too.
          key: ValueKey(view.cleared),
          hint: context.tr('project.list.search'),
          initialValue: view.query,
          onChanged: n.search,
        ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final mine in const [true, false])
              TmsChip(
                label: context.tr(mine ? 'projects.mine' : 'common.all'),
                selected: view.filter.mine == mine,
                onTap: () => n.showMine(mine),
              ),
            if (!simple)
              TmsChip(
                label: context.tr('projects.filter'),
                icon: TmsIcons.filter,
                count: view.narrowed == 0 ? null : view.narrowed,
                selected: view.narrowed > 0,
                onTap: () => designSheet<void>(
                  context,
                  title: context.tr('projects.filter'),
                  builder: (_) => const _FilterSheet(),
                ),
              ),
            TmsChip(
              label: context.tr('projects.sort.${view.sort.name}'),
              trailingIcon: TmsIcons.chevronDown,
              onTap: () async {
                final to = await showTmsOptionSheet<ProjectSort>(
                  context,
                  title: context.tr('projects.sort.title'),
                  options: [
                    for (final s in ProjectSort.values)
                      (value: s, label: context.tr('projects.sort.${s.name}')),
                  ],
                  selected: view.sort,
                );
                if (to != null) n.sortBy(to);
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet();

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late final _view = ref.read(projectListViewProvider);
  late String? _mode = _view.mode;
  late ProjectHealth? _health = _view.health;
  late String? _team = _view.filter.teamId;
  late String? _owner = _view.filter.ownerId;
  late bool? _confidential = _view.filter.confidential;

  /// A choice with "any" first. An empty string stands for it.
  Widget _choice(
    String label,
    String any,
    Iterable<(String, String)> options,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    final names = {'': any, for (final (id, name) in options) id: name};
    return TmsDropdownField<String>(
      label: label,
      value: names.containsKey(value) ? value! : '',
      options: [...names.keys],
      format: (id) => names[id] ?? id,
      onChanged: (id) => setState(() => onChanged(id.isEmpty ? null : id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teams = ref.watch(teamsProvider).value?.teams ?? const [];
    final people = ref.watch(projectPeopleProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        _choice(
          context.tr('project.new.step.level'),
          context.tr('projects.any_level'),
          [for (final m in planModes) (m, modeName(context, m))],
          _mode,
          (v) => _mode = v,
        ),
        _choice(
          context.tr('projects.status'),
          context.tr('projects.any_status'),
          [
            for (final h in ProjectHealth.values)
              (h.code, context.tr('projects.${h.code}')),
          ],
          _health?.code,
          (v) => _health = v == null ? null : ProjectHealth.parse(v),
        ),
        _choice(
          context.tr('projects.team'),
          context.tr('projects.all_teams'),
          [for (final t in teams) (t.id, t.name)],
          _team,
          (v) => _team = v,
        ),
        _choice(
          context.tr('projects.owner'),
          context.tr('projects.any_owner'),
          [for (final p in people) (p.id, p.name)],
          _owner,
          (v) => _owner = v,
        ),
        _choice(
          context.tr('project.edit.visibility'),
          context.tr('projects.any_visibility'),
          [
            for (final v in const ['public', 'confidential'])
              (v, context.tr('projects.$v')),
          ],
          switch (_confidential) {
            null => null,
            true => 'confidential',
            false => 'public',
          },
          (v) => _confidential = v == null ? null : v == 'confidential',
        ),
        TmsButton(
          label: context.tr('projects.show'),
          onPressed: () {
            ref
                .read(projectListViewProvider.notifier)
                .narrow(
                  mode: _mode,
                  health: _health,
                  teamId: _team,
                  ownerId: _owner,
                  confidential: _confidential,
                );
            Navigator.pop(context);
          },
        ),
        DesignButton(
          context.tr('projects.clear_filters'),
          secondary: true,
          onPressed: () {
            ref.read(projectListViewProvider.notifier).clear();
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
