import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_member_picker.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../admin/application/admin_controller.dart';
import '../../admin/presentation/widgets/invite_sheet.dart';
import '../../projects/application/project_members_controller.dart'
    show projectPeopleProvider;
import '../../projects/application/project_detail_controller.dart';
import '../../projects/domain/project.dart' show ProjectNotPublished;
import '../../projects/domain/project_templates.dart';
import '../../projects/presentation/widgets/new_project_template_card.dart';
import '../../tasks/application/individual_task_extras.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/gigs_controller.dart';
import '../application/new_gig.dart';
import 'widgets/gig_edit_sheet.dart' show gigOutcomeText;

part 'widgets/new_gig_fields.dart';
part 'widgets/new_gig_stages.dart';

/// Keys a church words its own way, as the web's `projects:church` copy.
const _programmeKeys = {
  'title',
  'name',
  'brief',
  'outcome_hint',
  'people',
  'people_hint_short',
  'people_hint',
  'milestone_hint',
  'create',
  'created',
};

/// The copy key for [key]: Church's programme wording where it differs,
/// otherwise the gig form's.
String newGigKey(bool programme, String key) =>
    programme && _programmeKeys.contains(key)
    ? 'church.programme.$key'
    : 'individual.new_gig.$key';

/// Opens New gig for [workspaceId], starting from [template] when given.
/// In a Church workspace it is New programme.
/// The active workspace when [workspaceId] is null.
void openNewGig(
  BuildContext context,
  String? workspaceId, {
  String? template,
}) => context.router.pushPath(
  Uri(
    path: TmsRoute.newGig.path,
    queryParameters: {'workspace': ?workspaceId, 'template': ?template},
  ).toString(),
);

/// The web's New gig form, full screen: a gig template or blank, the name
/// and what will be delivered, start and end dates, the people on it, and
/// stages of tasks. Creating it adds the gig to the top of Gigs. A church
/// gets New programme: its templates and wording, and creating it opens the
/// programme's page, as on the web.
class NewGigScreen extends ConsumerStatefulWidget {
  const NewGigScreen({super.key, this.workspaceId, this.template});

  /// The Individual workspace; the active one when null.
  final String? workspaceId;

  /// The gig template key to start from; blank when null.
  final String? template;

  @override
  ConsumerState<NewGigScreen> createState() => _NewGigScreenState();
}

class _NewGigScreenState extends ConsumerState<NewGigScreen> {
  final _name = TextEditingController();
  final _outcome = TextEditingController();
  late final String _id =
      widget.workspaceId ?? ref.read(activeWorkspaceIdProvider) ?? '';

  late final bool _programme =
      ref.read(activeWorkspaceKindProvider) == WorkspaceKind.church;

  NewGigController get _form => ref.read(newGigProvider(_id).notifier);

  String _key(String key) => newGigKey(_programme, key);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pick(widget.template);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _outcome.dispose();
    super.dispose();
  }

  String _stageName(int n) =>
      context.tr('individual.new_gig.stage_name', namedArgs: {'n': '$n'});

  void _pick(String? key) {
    final text = key == null
        ? null
        : (
            name: context.tr('projects.templates.$key.name'),
            purpose: context.tr('projects.templates.$key.purpose'),
          );
    _form.pick(key, text, _stageName(1));
    for (final (field, value) in [
      (_name, text?.name ?? ''),
      (_outcome, text?.purpose ?? ''),
    ]) {
      field.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  Future<void> _pickDate(DateTime current, ValueChanged<DateTime> set) async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (mounted && chosen != null) set(chosen);
  }

  Future<void> _invite() async {
    await showInviteSheet(context);
    if (mounted) ref.invalidate(projectPeopleProvider);
  }

  Future<void> _createProgramme(String name, String templateName) async {
    try {
      final project = await _form.createProgramme(
        stageName: _stageName,
        templateName: templateName,
      );
      if (project == null || !mounted) return;
      designToast(
        context,
        context.tr(_key('created'), namedArgs: {'name': name}),
      );
      ref.read(openedProjectProvider.notifier).open(project.id, project.name);
      await context.router.replacePath(TmsRoute.project.path);
    } on ProjectNotPublished catch (error) {
      // It exists, with its plan kept as a draft to publish from its page.
      if (!mounted) return;
      designToast(
        context,
        context.tr(
          'project.new.not_published',
          namedArgs: {'why': taskErrorMessage(context, error.cause)},
        ),
      );
      ref
          .read(openedProjectProvider.notifier)
          .open(error.project.id, error.project.name);
      await context.router.replacePath(TmsRoute.project.path);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    final state = ref.read(newGigProvider(_id));
    final name = state.name.trim();
    final template = state.template;
    final templateName = template == null
        ? ''
        : context.tr('projects.templates.$template.name');
    if (_programme) return _createProgramme(name, templateName);
    final outcome = await _form.create(
      stageName: _stageName,
      templateName: templateName,
    );
    if (!mounted) return;
    designToast(context, switch (outcome) {
      GigOutcome.saved => context.tr(
        'individual.new_gig.created',
        namedArgs: {'name': name},
      ),
      GigOutcome.partial => context.tr('individual.gig.started_partly'),
      _ => gigOutcomeText(context, outcome),
    });
    if (outcome != GigOutcome.failed && outcome != GigOutcome.invalid) {
      context.router.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newGigProvider(_id));
    final form = _form;
    final day = DateFormat.yMMMd(context.locale.toLanguageTag());
    final people = ref.watch(projectPeopleProvider);
    final me = form.me;
    return DesignPage(
      title: context.tr(_key('title')),
      headerTop: 12,
      gap: DesignSpace.section,
      leading: DesignIcon(
        icon: TmsIcons.close,
        label: context.tr('common.back'),
        onPressed: () => context.router.maybePop(),
      ),
      footer: Row(
        spacing: 10,
        children: [
          Expanded(
            child: TmsButton(
              label: context.tr('workspaces.cancel'),
              outlined: true,
              onPressed: () => context.router.maybePop(),
            ),
          ),
          Expanded(
            flex: 2,
            child: TmsButton(
              label: context.tr(
                state.taskCount == 0
                    ? 'individual.new_gig.need_tasks'
                    : _key('create'),
              ),
              busy: state.busy,
              busyLabel: context.tr('individual.new_gig.creating'),
              onPressed: state.ready ? _create : null,
            ),
          ),
        ],
      ),
      children: [
        TmsFormSection(
          label: context.tr('individual.new_gig.template'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in [
                ...(_programme ? churchTemplates : gigTemplates),
                null,
              ])
                TmsChip(
                  label: t == null
                      ? context.tr('individual.new_gig.blank')
                      : context.tr('projects.templates.${t.key}.name'),
                  icon: t == null ? TmsIcons.file : templateIcon(t.icon),
                  selected: state.template == t?.key,
                  onTap: () => _pick(t?.key),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.label,
          children: [
            TmsTextField(
              label: context.tr(_key('name')),
              hideLabel: true,
              controller: _name,
              hint: context.tr(_key('name')),
              textInputAction: TextInputAction.next,
              onChanged: form.setName,
            ),
            TmsTextField(
              label: context.tr(_key('brief')),
              hideLabel: true,
              controller: _outcome,
              hint: context.tr(_key('outcome_hint')),
              minLines: 2,
              maxLines: 4,
              onChanged: form.setOutcome,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.label,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: DesignSpace.item,
              children: [
                for (final (label, date, set) in [
                  ('individual.new_gig.start', state.start, form.setStart),
                  ('individual.new_gig.end', state.end, form.setEnd),
                ])
                  Expanded(
                    child: TmsFormSection(
                      label: context.tr(label),
                      child: TmsPickerBox(
                        icon: TmsIcons.calendar,
                        text: day.format(date),
                        onTap: () => _pickDate(date, set),
                      ),
                    ),
                  ),
              ],
            ),
            if (state.badDates)
              Semantics(
                liveRegion: true,
                child: Text(
                  context.tr('individual.new_gig.bad_dates'),
                  style: const TextStyle(fontSize: 12, color: DesignColor.rose),
                ),
              ),
          ],
        ),
        TmsFormSection(
          label: context.tr(_key('people')),
          helper: context.tr(_key('people_hint')),
          child: switch (people) {
            AsyncValue(value: final list?) => TmsMemberPicker(
              title: context.tr(_key('people')),
              placeholder: context.tr(_key('people_hint_short')),
              people: list,
              selected: state.people,
              meId: me,
              onChanged: form.setPeople,
              onInvite: ref.watch(canManageWorkspaceProvider) ? _invite : null,
            ),
            AsyncValue(hasError: true) => DesignLabel(
              context.tr('projects.wizard.people_failed'),
            ),
            _ => const LinearProgressIndicator(),
          },
        ),
        _GigStages(
          state: state,
          form: form,
          stageName: _stageName,
          milestoneHint: context.tr(_key('milestone_hint')),
        ),
      ],
    );
  }
}
