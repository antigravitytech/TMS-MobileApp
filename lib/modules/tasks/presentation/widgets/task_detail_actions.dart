part of '../task_detail_screen.dart';

/// The header's ⋯ menu, as on the web's task drawer: edit, move the target
/// date, copy, close, reopen and delete, each shown only when allowed.
enum _TaskMenu { edit, visibility, due, duplicate, close, reopen, delete }

List<_TaskMenu> _menuFor(TaskItem task) {
  final p = task.permissions;
  return [
    if (p.canEdit) _TaskMenu.edit,
    if (p.canEdit) _TaskMenu.visibility,
    if (p.canChangeDue && !task.finished) _TaskMenu.due,
    if (p.canEdit) _TaskMenu.duplicate,
    if (p.canClose && !task.finished) _TaskMenu.close,
    if (p.canEdit && task.finished) _TaskMenu.reopen,
    if (p.canDelete) _TaskMenu.delete,
  ];
}

(IconData, String) _menuLook(_TaskMenu item) => switch (item) {
  _TaskMenu.edit => (TmsIcons.edit, 'tasks.actions.edit'),
  _TaskMenu.visibility => (TmsIcons.lock, 'tasks.visibility_sheet.title'),
  _TaskMenu.due => (TmsIcons.editCalendar, 'tasks.actions.change_due'),
  _TaskMenu.duplicate => (TmsIcons.copy, 'tasks.actions.duplicate'),
  _TaskMenu.close => (TmsIcons.blocked, 'tasks.actions.close'),
  _TaskMenu.reopen => (TmsIcons.undo, 'tasks.actions.reopen'),
  _TaskMenu.delete => (TmsIcons.delete, 'tasks.actions.delete'),
};

extension on _TaskDetailScreenState {
  Future<void> _openMenu(TaskItem task) async {
    final items = _menuFor(task);
    final picked = await designSheet<_TaskMenu>(
      context,
      title: context.tr('tasks.actions.menu'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            DesignTile(
              title: context.tr(_menuLook(item).$2),
              icon: _menuLook(item).$1,
              color: item == _TaskMenu.delete ? DesignColor.red : null,
              onTap: () => Navigator.pop(sheet, item),
            ),
        ],
      ),
    );
    if (!mounted || picked == null) return;
    switch (picked) {
      case _TaskMenu.edit:
        await _editTask(context, task);
      case _TaskMenu.visibility:
        await _editVisibility(context, task);
      case _TaskMenu.due:
        final change = await _changeDue(context, task);
        if (change != null && mounted) {
          await _act(
            () => _task.changeDue(change.$1, change.$2),
            context.tr(
              'tasks.actions.due_saved',
              namedArgs: {
                'date': DateFormat.MMMd(
                  context.locale.toString(),
                ).format(change.$1),
              },
            ),
          );
        }
      case _TaskMenu.duplicate:
        await _duplicate();
      case _TaskMenu.close:
        final reason = await _askReason(
          context,
          title: 'tasks.actions.close_title',
          body: 'tasks.actions.close_body',
          name: task.assignee?.firstName ?? '',
          hint: 'tasks.actions.close_hint',
          confirm: 'tasks.actions.close',
        );
        if (reason != null && mounted) {
          await _act(
            () => _task.close(reason),
            context.tr('tasks.actions.closed'),
          );
        }
      case _TaskMenu.reopen:
        await _reopen(task);
      case _TaskMenu.delete:
        await _delete(task);
    }
  }

  Future<void> _reopen(TaskItem task) async {
    final reason = await _askReason(
      context,
      title: 'tasks.actions.reopen_title',
      body: 'tasks.actions.reopen_body',
      name: task.assignee?.firstName ?? '',
      hint: 'tasks.actions.reopen_hint',
      confirm: 'tasks.actions.reopen',
    );
    if (reason != null && mounted) {
      await _act(
        () => _task.reopen(reason),
        context.tr('tasks.actions.reopened'),
      );
    }
  }

  Future<void> _duplicate() async {
    try {
      final copy = await _task.duplicate();
      if (!mounted || copy == null) return;
      _showTab(0);
      designToast(
        context,
        context.tr(
          'tasks.actions.duplicated',
          namedArgs: {'ref': copy.reference},
        ),
      );
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  Future<void> _delete(TaskItem task) async {
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('tasks.actions.delete_title'),
      message: context.tr(
        'tasks.actions.delete_body',
        namedArgs: {'title': task.title},
      ),
      confirmLabel: context.tr('tasks.actions.delete'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (!sure || !mounted) return;
    try {
      await _task.delete();
      if (!mounted) return;
      designToast(context, context.tr('tasks.actions.deleted'));
      await context.router.maybePop();
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }
}

/// Asks for an optional reason before closing or reopening. Null when
/// dismissed; an empty string when no reason was given.
Future<String?> _askReason(
  BuildContext context, {
  required String title,
  required String body,
  required String name,
  required String hint,
  required String confirm,
}) {
  final reason = TextEditingController();
  return designSheet<String>(
    context,
    title: context.tr(title),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        Text(
          context.tr(body, namedArgs: {'name': name}),
          style: TextStyle(color: context.muted),
        ),
        TmsTextField(
          label: context.tr('tasks.actions.reason_optional'),
          hint: context.tr(hint),
          controller: reason,
          maxLines: 3,
        ),
        TmsButton(
          label: context.tr(confirm),
          onPressed: () => Navigator.pop(sheet, reason.text.trim()),
        ),
      ],
    ),
  ).whenComplete(reason.dispose);
}

/// The new target date and the reason the server requires.
Future<(DateTime, String)?> _changeDue(BuildContext context, TaskItem task) {
  final reason = TextEditingController();
  final today = DateUtils.dateOnly(DateTime.now());
  var due = task.due != null && !task.due!.isBefore(today) ? task.due : today;
  String? error;
  return designSheet<(DateTime, String)>(
    context,
    title: context.tr('tasks.actions.change_due'),
    builder: (sheet) => StatefulBuilder(
      builder: (context, refresh) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.section,
        children: [
          TmsFormSection(
            label: context.tr('tasks.actions.due_label'),
            child: TmsDateBox(
              value: due,
              empty: context.tr('tasks.actions.due_label'),
              enabled: true,
              firstDate: today,
              onPicked: (day) => refresh(() => due = day),
            ),
          ),
          TmsTextField(
            label: context.tr('tasks.actions.reason'),
            hint: context.tr('tasks.actions.due_hint'),
            controller: reason,
            maxLines: 3,
            errorText: error,
            onChanged: (_) {
              if (error != null) refresh(() => error = null);
            },
          ),
          TmsButton(
            label: context.tr('tasks.actions.due_save'),
            onPressed: () {
              if (reason.text.trim().isEmpty) {
                refresh(
                  () => error = context.tr('tasks.actions.reason_needed'),
                );
                return;
              }
              Navigator.pop(sheet, (due!, reason.text.trim()));
            },
          ),
        ],
      ),
    ),
  ).whenComplete(reason.dispose);
}
