import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../shared/design/attachment_source_sheet.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../../shared/widgets/tms_unsaved_guard.dart';
import '../../home/data/live_home_repository.dart' show ReportFile;
import '../../individual/application/clients_controller.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../application/individual_task_extras.dart';
import '../application/task_draft_attachments.dart';
import '../application/tasks_controller.dart';
import '../domain/task.dart';
import 'tasks_screen.dart' show taskErrorMessage;
import 'widgets/new_task_confirmation.dart';
import 'widgets/task_labels.dart';

part 'widgets/individual_task_fields.dart';
part 'widgets/individual_task_parts.dart';

/// New task in an Individual workspace, as on the web: always the owner's
/// own, with a start and end date, people to invite and a client.
class IndividualTaskForm extends ConsumerStatefulWidget {
  const IndividualTaskForm({super.key, required this.options});
  final TaskOptions options;

  @override
  ConsumerState<IndividualTaskForm> createState() => _IndividualTaskFormState();
}

class _IndividualTaskFormState extends ConsumerState<IndividualTaskForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  TaskPriority _priority = TaskPriority.medium;
  late DateTime _start = _today;
  // The web starts a new task with three days to do it.
  late DateTime _end = _today.add(const Duration(days: 3));
  bool _busy = false;
  TaskItem? _created;
  final _draftKey = Object();
  late final _attachments = taskDraftAttachmentsProvider(_draftKey);

  static DateTime get _today => DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final extras = ref.read(individualTaskExtrasProvider);
    final client = extras.client.trim();
    setState(() => _busy = true);
    try {
      final task = await ref.read(createTaskProvider)(
        TaskDraft(
          title: _title.text,
          description: [
            extras.describe(_description.text),
            if (client.isNotEmpty)
              context.tr(
                'tasks.individual.client_line',
                namedArgs: {'name': client},
              ),
          ].where((part) => part.isNotEmpty).join('\n\n'),
          type: TaskType.standalone,
          assignee: widget.options.me,
          start: _start,
          due: _end,
          priority: _priority,
          confidential: false,
          attachments: ref.read(_attachments).files,
          imageIds: extras.imageIds,
        ),
      );
      if (mounted) await _sendInvites(context, ref);
      if (mounted) {
        ref.read(_attachments.notifier).clear();
        setState(() => _created = task);
      }
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _again() => setState(() {
    _title.clear();
    _description.clear();
    _created = null;
  });

  @override
  Widget build(BuildContext context) {
    final created = _created;
    final images = ref.watch(
      individualTaskExtrasProvider.select((extras) => extras.images),
    );
    final typed =
        _title.text.trim().isNotEmpty ||
        _description.text.trim().isNotEmpty ||
        images.isNotEmpty;
    return UnsavedChangesGuard(
      dirty: typed && created == null && !_busy,
      titleKey: 'tasks.discard_title',
      messageKey: 'tasks.discard_body',
      child: Stack(
        children: [
          _form(context),
          if (created != null)
            Positioned.fill(
              child: NewTaskConfirmation(
                id: created.reference,
                person: created.assignee?.name ?? '',
                due: taskDueText(context, created.due),
                onAgain: _again,
              ),
            ),
        ],
      ),
    );
  }

  Widget _form(BuildContext context) {
    final picking = ref.watch(_attachments.select((draft) => draft.picking));
    final uploading = ref.watch(
      individualTaskExtrasProvider.select((extras) => extras.uploading),
    );
    final ready =
        _title.text.trim().isNotEmpty && !_busy && !picking && !uploading;
    return DesignPage(
      title: context.tr('common.new_task'),
      headerTop: 12,
      gap: DesignSpace.section,
      leading: DesignIcon(
        icon: TmsIcons.close,
        label: context.tr('common.back'),
        onPressed: () => context.router.maybePop(),
      ),
      footer: _created != null
          ? null
          : TmsButton(
              label: context.tr('tasks.create_task'),
              busy: _busy,
              onPressed: ready ? _create : null,
            ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TextField(
              controller: _title,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: context.tr('tasks.individual.title'),
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            _DescriptionBox(
              controller: _description,
              onChanged: () => setState(() {}),
              images: ref.watch(environmentProvider).isLive,
            ),
          ],
        ),
        TmsFormSection(
          label: context.tr('tasks.individual.dates'),
          child: _TaskDates(
            start: _start,
            end: _end,
            today: _today,
            onChanged: (start, end) => setState(() {
              _start = start;
              _end = end;
            }),
          ),
        ),
        const _IndividualTaskFields(),
        TmsFormSection(
          label: context.tr('common.priority'),
          child: _PriorityChoice(
            value: _priority,
            onChanged: (value) => setState(() => _priority = value),
          ),
        ),
        _AttachBox(draftKey: _draftKey, enabled: !_busy),
      ],
    );
  }
}
