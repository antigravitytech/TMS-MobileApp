part of '../individual_task_form.dart';

/// The description in a box, with its pictures under the text and an Image
/// action. [images] is false where nothing can host a picture.
class _DescriptionBox extends ConsumerWidget {
  const _DescriptionBox({
    required this.controller,
    required this.onChanged,
    required this.images,
  });
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool images;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    FocusScope.of(context).unfocus();
    try {
      await ref.read(individualTaskExtrasProvider.notifier).addImage();
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extras = ref.watch(individualTaskExtrasProvider);
    final actions = ref.read(individualTaskExtrasProvider.notifier);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            minLines: 3,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: context.tr('tasks.individual.description_hint'),
              hintMaxLines: 3,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (extras.images.isNotEmpty || extras.uploading)
            Padding(
              padding: const EdgeInsets.only(top: DesignSpace.label),
              child: Wrap(
                spacing: DesignSpace.label,
                runSpacing: DesignSpace.label,
                children: [
                  for (final image in extras.images)
                    _Thumbnail(
                      image,
                      onRemove: () => actions.removeImage(image),
                    ),
                  if (extras.uploading)
                    const SizedBox.square(
                      dimension: 56,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (images)
            TextButton.icon(
              onPressed: extras.uploading ? null : () => _add(context, ref),
              icon: const Icon(TmsIcons.image, size: 16),
              label: Text(context.tr('tasks.individual.image')),
              style: TextButton.styleFrom(
                foregroundColor: context.muted,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                textStyle: Theme.of(context).textTheme.labelMedium,
              ),
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.image, {required this.onRemove});
  final ReportFile image;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 56,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            image.url,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            semanticLabel: image.name,
            errorBuilder: (context, _, _) => ColoredBox(
              color: context.raised,
              child: Icon(TmsIcons.image, color: context.muted),
            ),
          ),
        ),
        PositionedDirectional(
          top: -6,
          end: -6,
          child: Semantics(
            button: true,
            label: context.tr(
              'tasks.remove_attachment',
              namedArgs: {'name': image.name},
            ),
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: context.raised,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.outline),
                ),
                child: const Icon(TmsIcons.close, size: 12),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Start and end side by side. The end never comes before the start, nor
/// before today.
class _TaskDates extends StatelessWidget {
  const _TaskDates({
    required this.start,
    required this.end,
    required this.today,
    required this.onChanged,
  });
  final DateTime start, end, today;
  final void Function(DateTime start, DateTime end) onChanged;

  Future<DateTime?> _pick(BuildContext context, DateTime day, DateTime first) =>
      showDatePicker(
        context: context,
        initialDate: day,
        firstDate: first,
        lastDate: DateTime(today.year + 5),
        switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
        switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
      );

  Widget _box(
    BuildContext context,
    String key,
    DateTime day,
    VoidCallback on,
  ) => Expanded(
    child: Semantics(
      label: context.tr(key),
      button: true,
      child: TmsPickerBox(
        icon: TmsIcons.calendar,
        text: MaterialLocalizations.of(context).formatShortDate(day),
        onTap: on,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    spacing: DesignSpace.label,
    children: [
      _box(context, 'tasks.individual.start', start, () async {
        final first = DateTime(today.year - 1);
        final day = await _pick(context, start, first);
        if (day != null) onChanged(day, day.isAfter(end) ? day : end);
      }),
      _box(context, 'tasks.individual.end', end, () async {
        final first = start.isAfter(today) ? start : today;
        final day = await _pick(context, end, first);
        if (day != null) onChanged(start, day);
      }),
    ],
  );
}

/// Low, medium, high and critical, each with its icon and colour.
class _PriorityChoice extends StatelessWidget {
  const _PriorityChoice({required this.value, required this.onChanged});
  final TaskPriority value;
  final ValueChanged<TaskPriority> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: DesignSpace.label,
    runSpacing: DesignSpace.label,
    children: [
      for (final priority in TaskPriority.values)
        TmsChip(
          label: taskPriorityText(context, priority),
          icon: switch (priority) {
            TaskPriority.low => TmsIcons.priorityLow,
            TaskPriority.medium => TmsIcons.priorityMedium,
            TaskPriority.high => TmsIcons.priorityHigh,
            TaskPriority.critical => TmsIcons.flame,
          },
          color: switch (priority) {
            TaskPriority.low => context.muted,
            TaskPriority.medium => DesignColor.blue,
            TaskPriority.high => const Color(0xfff59562),
            TaskPriority.critical => DesignColor.red,
          },
          selected: priority == value,
          onTap: () => onChanged(priority),
        ),
    ],
  );
}

/// A boxed "Attach files" action with the chosen files listed under it.
class _AttachBox extends ConsumerWidget {
  const _AttachBox({required this.draftKey, required this.enabled});
  final Object draftKey;
  final bool enabled;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    FocusScope.of(context).unfocus();
    final source = await chooseAttachmentSource(
      context,
      title: context.tr('tasks.attach_files'),
    );
    if (!context.mounted || source == null) return;
    final picked = await ref
        .read(taskDraftAttachmentsProvider(draftKey).notifier)
        .pick(source);
    if (!picked && context.mounted) {
      designToast(context, context.tr('files.the_file_picker_could_not_open'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = taskDraftAttachmentsProvider(draftKey);
    final draft = ref.watch(provider);
    final editable = enabled && !draft.picking;
    final count = draft.files.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.label,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: editable ? () => _pick(context, ref) : null,
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: context.outline, width: 1.5),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: DesignSpace.label,
                children: [
                  draft.picking
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(TmsIcons.upload, size: 18, color: context.muted),
                  Flexible(
                    child: Text(
                      count == 0
                          ? context.tr('tasks.attach_files')
                          : context.plural('tasks.individual.attached', count),
                      style: TextStyle(color: context.muted, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (count > 0)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (index, file) in draft.files.indexed)
                Semantics(
                  button: true,
                  label: context.tr(
                    'tasks.remove_attachment',
                    namedArgs: {'name': file.name},
                  ),
                  child: TmsChip(
                    label: file.name,
                    compact: true,
                    icon: TmsIcons.file,
                    trailingIcon: TmsIcons.close,
                    onTap: editable
                        ? () => ref.read(provider.notifier).remove(index)
                        : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
