import 'dart:ui' as ui;
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../../shared/widgets/tms_unsaved_guard.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/attachment_source_sheet.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../individual/application/clients_controller.dart';
import '../../workspace/application/active_workspace_kind.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/individual_task_extras.dart';
import '../application/task_draft_attachments.dart';
import '../application/tasks_controller.dart';
import '../domain/task.dart';
import 'family_task_form.dart';
import 'tasks_screen.dart' show taskErrorMessage;
import 'widgets/task_labels.dart';

part 'widgets/individual_task_fields.dart';
part 'widgets/new_task_attachments.dart';
part 'widgets/new_task_options.dart';
part 'widgets/new_task_type.dart';
part 'widgets/new_task_confirmation.dart';

/// New task, shaped by the workspace as on the web: Family picks a chore,
/// homework, errand or reminder for several people; Individual tasks are
/// the owner's own, with people to invite and a client; Business and
/// Specials keep the full form.
class NewTaskScreen extends ConsumerWidget {
  const NewTaskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(activeWorkspaceKindProvider);
    final title = context.tr(
      kind == WorkspaceKind.church ? 'tasks.new_assignment' : 'common.new_task',
    );
    return switch (ref.watch(taskOptionsProvider)) {
      AsyncValue(value: final o?) => switch (kind) {
        WorkspaceKind.family => FamilyTaskForm(options: o),
        _ => _StandardTaskForm(
          options: o,
          title: title,
          individual: kind == WorkspaceKind.individual,
        ),
      },
      AsyncValue(:final error?) => DesignPage(
        title: title,
        children: [
          DesignLabel(taskErrorMessage(context, error)),
          DesignButton(
            context.tr('workspaces.try_again'),
            onPressed: () => ref.invalidate(taskOptionsProvider),
          ),
        ],
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _StandardTaskForm extends ConsumerStatefulWidget {
  const _StandardTaskForm({
    required this.options,
    required this.title,
    required this.individual,
  });
  final TaskOptions options;
  final String title;

  /// The owner's own task: no type, assignee or confidentiality.
  final bool individual;

  @override
  ConsumerState<_StandardTaskForm> createState() => _StandardTaskFormState();
}

class _StandardTaskFormState extends ConsumerState<_StandardTaskForm> {
  final title = TextEditingController();
  final description = TextEditingController();
  TaskType type = TaskType.standalone;
  TaskPriority priority = TaskPriority.medium;
  TaskPerson? person;
  (String, String)? place;
  late DateTime due = _friday;
  bool customDue = false;
  bool confidential = false, busy = false;
  TaskItem? created;
  final _draftKey = Object();
  late final attachmentDraft = taskDraftAttachmentsProvider(_draftKey);

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// This week's Friday, or next week's when today is Friday or later.
  static DateTime get _friday {
    final ahead = (DateTime.friday - _today.weekday) % 7;
    return _today.add(Duration(days: ahead == 0 ? 7 : ahead));
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  TaskPerson _assignee(TaskOptions options) => widget.individual
      ? options.me
      : person ?? options.people.firstOrNull ?? options.me;

  Future<void> _create(TaskOptions options) async {
    final assignee = _assignee(options);
    final extras = ref.read(individualTaskExtrasProvider);
    final client = extras.client.trim();
    setState(() => busy = true);
    try {
      final task = await ref.read(createTaskProvider)(
        TaskDraft(
          title: title.text,
          description: [
            description.text.trim(),
            if (widget.individual && client.isNotEmpty)
              context.tr(
                'tasks.individual.client_line',
                namedArgs: {'name': client},
              ),
          ].where((line) => line.isNotEmpty).join('\n\n'),
          type: type,
          assignee: assignee,
          due: due,
          priority: priority,
          confidential: confidential,
          projectId: type == TaskType.project ? place?.$1 : null,
          teamId: type == TaskType.team ? place?.$1 : null,
          attachments: ref.read(attachmentDraft).files,
        ),
      );
      if (widget.individual && mounted) await _sendInvites(context, ref);
      if (mounted) {
        ref.read(attachmentDraft.notifier).clear();
        setState(() => created = task);
      }
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = this.created;
    final typed =
        title.text.trim().isNotEmpty || description.text.trim().isNotEmpty;
    return UnsavedChangesGuard(
      dirty: typed && created == null && !busy,
      titleKey: 'tasks.discard_title',
      messageKey: 'tasks.discard_body',
      child: Stack(
        children: [
          _form(context, widget.options),
          if (created != null)
            Positioned.fill(
              child: _TaskConfirmation(
                id: created.reference,
                person: created.assignee?.name ?? '',
                due: taskDueText(context, created.due),
                onAgain: () => setState(() {
                  title.clear();
                  description.clear();
                  this.created = null;
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _form(BuildContext context, TaskOptions options) {
    final picking = ref.watch(attachmentDraft.select((draft) => draft.picking));
    final people = [options.me, ...options.people];
    // Like the design, a colleague is picked until someone else is chosen.
    final assignee = _assignee(options);
    final places = _taskPlaces(type, options);
    final chosenPlace = places.contains(place) ? place : places.firstOrNull;
    final needsPlace =
        (type == TaskType.project || type == TaskType.team) &&
        chosenPlace == null;
    String personLabel(TaskPerson p) =>
        p.id == options.me.id ? context.tr('common.me') : p.firstName;
    final individual = widget.individual;
    return DesignPage(
      title: widget.title,
      headerTop: 12,
      gap: DesignSpace.section,
      leading: DesignIcon(
        icon: TmsIcons.close,
        label: context.tr('common.back'),
        onPressed: () => context.router.maybePop(),
      ),
      footer: created != null
          ? null
          : DesignButton(
              individual
                  ? context.tr('tasks.create_task')
                  : context.tr(
                      'tasks.create_and_assign',
                      namedArgs: {'person': personLabel(assignee)},
                    ),
              onPressed:
                  title.text.trim().isEmpty || busy || picking || needsPlace
                  ? null
                  : () {
                      place = chosenPlace;
                      _create(options);
                    },
            ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.item,
          children: [
            TextField(
              controller: title,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                border: UnderlineInputBorder(),
                hintText: context.tr('tasks.what_needs_doing'),
                isDense: true,
              ),
            ),
            TextField(
              controller: description,
              onChanged: (_) => setState(() {}),
              maxLines: 2,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: context.tr('tasks.description_hint'),
                isDense: true,
              ),
            ),
          ],
        ),
        if (!individual)
          TmsFormSection(
            label: context.tr('tasks.type'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.item,
              children: [
                _TaskTypeSwitch(
                  type: type,
                  onChanged: (t) => setState(() {
                    type = t;
                    place = null;
                  }),
                ),
                if (type != TaskType.standalone)
                  _TaskPlaceCard(
                    type: type,
                    places: places,
                    chosen: chosenPlace,
                    onChanged: (p) => setState(() => place = p),
                  ),
              ],
            ),
          ),
        if (!individual)
          TmsFormSection(
            label: context.tr('tasks.assign_to'),
            child: _TaskAssignees(
              people: people,
              selected: assignee,
              label: personLabel,
              onSelected: (p) => setState(() => person = p),
            ),
          ),
        TmsFormSection(
          label: context.tr('tasks.due'),
          helper: context.tr('tasks.this_becomes_the_original_target_it_never'),
          child: _TaskDueOptions(
            due: due,
            custom: customDue,
            today: _today,
            friday: _friday,
            onChanged: (day, {required custom}) => setState(() {
              due = day;
              customDue = custom;
            }),
          ),
        ),
        if (individual)
          _IndividualTaskFields(
            workspaceId: ref.watch(activeWorkspaceIdProvider),
          ),
        TmsFormSection(
          label: context.tr('common.priority'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, p) in TaskPriority.values.indexed)
                _TaskChip(
                  taskPriorityText(context, p),
                  selected: priority == p,
                  color: [
                    context.muted,
                    DesignColor.amber,
                    const Color(0xfff59562),
                    DesignColor.red,
                  ][i],
                  onTap: () => setState(() => priority = p),
                ),
            ],
          ),
        ),
        _TaskPrivacy(
          value: confidential,
          onChanged: individual
              ? null
              : (value) => setState(() => confidential = value),
          attachments: _NewTaskAttachments(draftKey: _draftKey, enabled: !busy),
        ),
      ],
    );
  }
}
