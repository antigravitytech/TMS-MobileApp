part of '../project_detail_screen.dart';

extension on _ProjectDetailScreenState {
  /// The project's ⋯ menu.
  Future<void> _actions(ProjectDetail p) async {
    final choice = await designSheet<String>(
      context,
      title: context.tr('project.actions'),
      builder: (sheet) => DesignSection(
        children: [
          DesignTile(
            icon: TmsIcons.taskAdd,
            title: context.tr('project.add_task'),
            onTap: () => Navigator.pop(sheet, 'task'),
          ),
          if (p.canManage && !p.closed) ...[
            DesignTile(
              icon: TmsIcons.add,
              color: DesignColor.teal,
              title: context.tr('project.add_deliverable.title'),
              onTap: () => Navigator.pop(sheet, 'deliverable'),
            ),
            DesignTile(
              icon: TmsIcons.flag,
              color: DesignColor.amber,
              title: context.tr('project.add_milestone.title'),
              onTap: () => Navigator.pop(sheet, 'milestone'),
            ),
          ],
          if (p.canManage && !p.closed)
            DesignTile(
              icon: TmsIcons.dashboard,
              color: DesignColor.purple,
              title: context.tr('project.mode.title'),
              subtitle: p.mode,
              onTap: () => Navigator.pop(sheet, 'mode'),
            ),
          if (p.canManage)
            DesignTile(
              icon: p.closed ? TmsIcons.undo : TmsIcons.checkCircle,
              color: p.closed ? DesignColor.amber : DesignColor.green,
              title: context.tr(
                p.closed ? 'project.close.reopen' : 'project.close.title',
              ),
              onTap: () => Navigator.pop(sheet, 'close'),
            ),
          // Live projects only; the preview's projects keep their data.
          if ((p.canManage || ref.read(canManageWorkspaceProvider)) &&
              ref.read(environmentProvider).isLive)
            DesignTile(
              icon: TmsIcons.delete,
              color: DesignColor.red,
              title: context.tr('project.delete.title'),
              onTap: () => Navigator.pop(sheet, 'delete'),
            ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'task':
        _addTask();
      case 'milestone':
        await showAddMilestoneSheet(context, p);
      case 'deliverable':
        await showAddDeliverableSheet(context, p);
      case 'close':
        await showCloseProjectSheet(context, p);
      case 'mode':
        await _changeMode(p);
      case 'delete':
        await _delete(p);
    }
  }

  /// Deletes the project after a confirm, then leaves its page.
  Future<void> _delete(ProjectDetail p) async {
    if (!await showTmsConfirmDialog(
          context,
          title: context.tr(
            'project.delete.confirm_title',
            namedArgs: {'name': p.name},
          ),
          message: context.tr('project.delete.confirm_body'),
          confirmLabel: context.tr('project.delete.title'),
          icon: TmsIcons.delete,
          destructive: true,
        ) ||
        !mounted) {
      return;
    }
    try {
      await ref.read(deleteProjectProvider)(p.id);
      if (!mounted) return;
      designToast(context, context.tr('project.delete.done'));
      await Navigator.maybePop(context);
    } catch (error) {
      if (mounted) projectError(context, error);
    }
  }
}
