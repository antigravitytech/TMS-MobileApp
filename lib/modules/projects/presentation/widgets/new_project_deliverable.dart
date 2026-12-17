import '../../../../shared/widgets/tms_option_sheet.dart';
import 'new_project_ui.dart';

part 'new_project_task_row.dart';

/// Picks someone from the team, or nobody. Null when nothing was picked; an
/// empty id stands for nobody.
Future<String?> _pickPerson(
  BuildContext context,
  NewProjectPeople people,
  List<String> team, {
  required String title,
  required String? selected,
  required String none,
}) => showTmsOptionSheet<String>(
  context,
  title: title,
  options: [
    for (final id in team) (value: id, label: people.nameOf(id)),
    (value: '', label: none),
  ],
  selected: selected ?? '',
);

/// A number typed into a budget box; null when it's empty or not a number.
double? budgetOf(String text) =>
    double.tryParse(text.trim().replaceAll(',', ''));

/// A budget as it's typed: no decimals when there are none.
String budgetText(double? amount) => amount == null
    ? ''
    : amount == amount.roundToDouble()
    ? '${amount.round()}'
    : '$amount';

/// A deliverable of the work plan with its tasks.
class PlannedDeliverable extends ConsumerStatefulWidget {
  const PlannedDeliverable(
    this.item, {
    super.key,
    required this.at,
    required this.giver,
  });
  final TemplateDeliverable item;
  final int at;

  /// Whoever tapping a task's face gives it to.
  final String? giver;

  @override
  ConsumerState<PlannedDeliverable> createState() => _PlannedState();
}

class _PlannedState extends ConsumerState<PlannedDeliverable> {
  var _open = true;
  var _more = false;

  /// The task just added, to type into straight away.
  String? _added;

  void _add(int at) {
    final uid = ref
        .read(newProjectProvider.notifier)
        .addTask(widget.item.key, at, owner: widget.giver);
    setState(() => _added = uid);
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final n = ref.read(newProjectProvider.notifier);
    final people = ref.watch(newProjectPeopleProvider);
    final item = widget.item;
    final days = item.tasks.fold(0, (n, t) => n + t.duration);
    final flow = flowOf(item);
    return ProjectCard(
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: TmsTextField(
                label: context.tr('project.te.del_name'),
                hideLabel: true,
                hint: context.tr('project.te.del_ph'),
                initialValue: item.name,
                maxLength: 200,
                fillColor: context.background,
                onChanged: (v) =>
                    n.updateDeliverable(item.key, (d) => d.copyWith(name: v)),
              ),
            ),
            KitIconButton(
              icon: _open ? TmsIcons.chevronUp : TmsIcons.chevronDown,
              tooltip: context.tr(
                _open ? 'project.wp.hide' : 'project.wp.show',
              ),
              onPressed: () => setState(() => _open = !_open),
            ),
          ],
        ),
        DesignLabel(
          context.plural(
            'project.wp.size',
            item.tasks.length,
            namedArgs: {'days': '$days'},
          ),
        ),
        if (_open) ...[
          for (final (i, t) in item.tasks.indexed)
            _TaskRow(
              t,
              key: ValueKey(t.uid),
              item: item,
              at: i,
              giver: widget.giver,
              lead: leadOf(item, d.owner, d.workers),
              autofocus: t.uid == _added,
              onEnter: () => _add(i + 1),
            ),
          ProjectAdd(
            context.tr('project.te.add_task'),
            () => _add(item.tasks.length),
          ),
          if (item.tasks.length > 1)
            TmsFormSection(
              label: context.tr('project.wp.flow'),
              child: KitSegment<TaskFlow>(
                values: const [TaskFlow.line, TaskFlow.together],
                selected: flow == TaskFlow.mixed ? null : flow,
                label: (f) => context.tr('project.wp.${f.name}'),
                onChanged: (f) =>
                    n.setFlow(item.key, together: f == TaskFlow.together),
              ),
            ),
          DesignButton(
            context.tr('project.wp.more'),
            icon: TmsIcons.settings,
            secondary: true,
            onPressed: () => setState(() => _more = !_more),
          ),
          if (_more) _Details(item, at: widget.at, people: people),
        ],
      ],
    );
  }
}

/// What a deliverable needs beyond its tasks, by level of detail.
class _Details extends ConsumerWidget {
  const _Details(this.item, {required this.at, required this.people});
  final TemplateDeliverable item;
  final int at;
  final NewProjectPeople people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(newProjectProvider.select((s) => s.draft));
    final n = ref.read(newProjectProvider.notifier);
    final all = d.plan!.deliverables;
    final level = modeLevel(d.mode);
    void update(TemplateDeliverable Function(TemplateDeliverable d) to) =>
        n.updateDeliverable(item.key, to);
    Widget field(
      String label,
      String value,
      ValueChanged<String> onChanged, {
      String? hint,
      bool number = false,
      bool lines = false,
      Key? key,
    }) => TmsTextField(
      key: key,
      label: context.tr(label),
      hint: hint == null ? null : context.tr(hint),
      initialValue: value,
      fillColor: context.background,
      minLines: lines ? 2 : null,
      maxLines: lines ? 5 : 1,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      onChanged: onChanged,
    );
    final lead = d.workers.contains(item.owner) ? item.owner : null;
    final auto = context.tr(
      'project.wp.lead_auto',
      namedArgs: {
        'name': people.firstOf(
          leadOf(item.copyWith(owner: () => null), d.owner, d.workers),
        ),
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        field(
          'project.te.accept',
          item.accept,
          (v) => update((d) => d.copyWith(accept: v)),
          hint: 'project.te.accept_ph',
          lines: true,
        ),
        if (d.workers.length > 1)
          TmsFormSection(
            label: context.tr('project.wp.lead'),
            child: DesignSection(
              children: [
                DesignTile(
                  title: lead == null ? auto : people.nameOf(lead),
                  icon: TmsIcons.person,
                  onTap: () async {
                    final to = await _pickPerson(
                      context,
                      people,
                      d.workers,
                      title: context.tr('project.wp.lead'),
                      selected: lead,
                      none: auto,
                    );
                    if (to != null) {
                      update(
                        (d) => d.copyWith(owner: () => to.isEmpty ? null : to),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        if (level >= 1)
          field(
            'project.te.phase',
            item.phase ?? '',
            (v) => update(
              (d) => d.copyWith(phase: () => v.trim().isEmpty ? null : v),
            ),
            hint: 'project.te.phase_ph',
          ),
        if (level >= 2)
          field(
            'project.te.del_budget',
            budgetText(item.budget),
            (v) => update(
              (d) => d.copyWith(
                budget: () => switch (budgetOf(v)) {
                  final n? when n >= 0 => n,
                  _ => null,
                },
              ),
            ),
            number: true,
          ),
        if (at > 0)
          TmsFormSection(
            label: context.tr('project.te.after'),
            helper: context.tr(
              item.after.isEmpty
                  ? 'project.te.parallel'
                  : 'project.te.after_hint',
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, other) in all.take(at).indexed)
                  TmsChip(
                    label: other.name.isEmpty ? '#${i + 1}' : other.name,
                    selected: item.after.contains(other.key),
                    onTap: () => n.toggleAfter(item.key, other.key),
                  ),
              ],
            ),
          ),
        SwitchListTile(
          value: item.milestone != null,
          title: Text(context.tr('project.te.milestone_toggle')),
          contentPadding: EdgeInsets.zero,
          onChanged: (on) => update(
            (d) => d.copyWith(
              milestone: () => !on
                  ? null
                  : d.name.trim().isEmpty
                  ? context.tr('project.te.milestone_default')
                  : d.name,
            ),
          ),
        ),
        if (item.milestone case final name?)
          field(
            'project.te.milestone_ph',
            name,
            (v) => update((d) => d.copyWith(milestone: () => v)),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (at > 0)
              KitMiniButton(
                context.tr('projects.wizard.up'),
                onPressed: () => n.moveDeliverable(at, at - 1),
              ),
            if (at < all.length - 1)
              KitMiniButton(
                context.tr('projects.wizard.down'),
                onPressed: () => n.moveDeliverable(at, at + 1),
              ),
            KitMiniButton(
              context.tr('project.te.duplicate'),
              onPressed: () => n.duplicateDeliverable(
                at,
                context.tr(
                  'project.te.copy_of',
                  namedArgs: {'name': item.name},
                ),
              ),
            ),
            if (all.length > 1)
              KitMiniButton(
                context.tr('project.te.remove_del'),
                onPressed: () => n.removeDeliverable(item.key),
              ),
          ],
        ),
      ],
    );
  }
}
