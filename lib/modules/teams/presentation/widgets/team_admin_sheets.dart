import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_icon_action.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../admin/application/admin_controller.dart' show membersProvider;
import '../../../admin/domain/admin.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/teams_controller.dart';
import '../../domain/team.dart';

part 'team_people_sheet.dart';

enum _TeamAction { edit, people, lane, lead, delete }

/// The team page's ⋯ menu, as the web's team settings: edit, people,
/// a new lane, and for workspace managers the lead and delete. Answers
/// true when the team was deleted.
Future<bool> showTeamAdminMenu(
  BuildContext context,
  WidgetRef ref,
  TeamDetail team, {
  required bool workspaceManager,
}) async {
  final picked = await designSheet<_TeamAction>(
    context,
    title: team.name,
    builder: (sheet) => DesignSection(
      children: [
        for (final a in _TeamAction.values)
          if (workspaceManager ||
              (a != _TeamAction.lead && a != _TeamAction.delete))
            DesignTile(
              icon: switch (a) {
                _TeamAction.edit => TmsIcons.edit,
                _TeamAction.people => TmsIcons.addPerson,
                _TeamAction.lane => TmsIcons.add,
                _TeamAction.lead => TmsIcons.crown,
                _TeamAction.delete => TmsIcons.delete,
              },
              color: a == _TeamAction.delete ? DesignColor.red : null,
              title: context.tr('teams.admin.${a.name}'),
              onTap: () => Navigator.pop(sheet, a),
            ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return false;
  final notifier = ref.read(teamDetailProvider(team.id).notifier);
  if (picked == _TeamAction.delete) {
    if (!await showTmsConfirmDialog(
          context,
          title: context.tr(
            'teams.admin.delete_title',
            namedArgs: {'name': team.name},
          ),
          message: context.tr('teams.admin.delete_body'),
          confirmLabel: context.tr('teams.admin.delete'),
          icon: TmsIcons.delete,
          destructive: true,
        ) ||
        !context.mounted) {
      return false;
    }
    try {
      await notifier.delete();
      if (context.mounted) {
        designToast(context, context.tr('teams.admin.deleted'));
      }
      return true;
    } catch (error) {
      if (context.mounted) {
        designToast(context, taskErrorMessage(context, error));
      }
      return false;
    }
  }
  await designSheet<void>(
    context,
    title: context.tr('teams.admin.${picked.name}'),
    builder: (_) => switch (picked) {
      _TeamAction.edit => _TeamEditForm(team),
      _TeamAction.lane => _TeamLaneForm(team),
      _TeamAction.people => _TeamPeople(team.id),
      _ => _TeamLeadForm(team),
    },
  );
  return false;
}

/// Runs a save from a sheet: a toast, then the sheet closes.
Future<void> _save(
  BuildContext context,
  Future<void> Function() write,
  String toast,
) async {
  try {
    await write();
    if (!context.mounted) return;
    designToast(context, context.tr(toast));
    Navigator.pop(context);
  } on TeamInputError {
    if (context.mounted) {
      designToast(context, context.tr('teams.new.name_required'));
    }
  } catch (error) {
    if (context.mounted) designToast(context, taskErrorMessage(context, error));
  }
}

/// Active workspace members as picker choices.
List<TmsMember> _people(WidgetRef ref) => [
  for (final m in ref.watch(membersProvider).value ?? const <WorkspaceMember>[])
    if (m.status == MemberStatus.active)
      (
        id: m.personId,
        name: m.name,
        detail: m.jobTitle.isEmpty ? m.email : m.jobTitle,
        photo: m.photo,
      ),
];

class _TeamEditForm extends ConsumerStatefulWidget {
  const _TeamEditForm(this.team);
  final TeamDetail team;
  @override
  ConsumerState<_TeamEditForm> createState() => _TeamEditFormState();
}

class _TeamEditFormState extends ConsumerState<_TeamEditForm> {
  late final _name = TextEditingController(text: widget.team.name);
  late final _about = TextEditingController(text: widget.team.description);
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      TmsTextField(
        label: context.tr('teams.new.name'),
        controller: _name,
        markRequired: true,
      ),
      TmsTextField(
        label: context.tr('teams.admin.description'),
        hint: context.tr('teams.admin.description_hint'),
        controller: _about,
        minLines: 2,
        maxLines: 4,
      ),
      TmsButton(
        label: context.tr('teams.admin.save'),
        busy: _busy,
        onPressed: () async {
          setState(() => _busy = true);
          await _save(
            context,
            () => ref
                .read(teamDetailProvider(widget.team.id).notifier)
                .edit(name: _name.text, description: _about.text),
            'teams.admin.saved',
          );
          if (mounted) setState(() => _busy = false);
        },
      ),
    ],
  );
}

class _TeamLaneForm extends ConsumerStatefulWidget {
  const _TeamLaneForm(this.team);
  final TeamDetail team;
  @override
  ConsumerState<_TeamLaneForm> createState() => _TeamLaneFormState();
}

class _TeamLaneFormState extends ConsumerState<_TeamLaneForm> {
  final _name = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      DesignLabel(context.tr('teams.admin.lane_body')),
      TmsTextField(
        label: context.tr('teams.admin.lane_name'),
        hint: context.tr('teams.admin.lane_hint'),
        controller: _name,
        autofocus: true,
        markRequired: true,
      ),
      TmsButton(
        label: context.tr('teams.admin.lane_save'),
        busy: _busy,
        onPressed: () async {
          setState(() => _busy = true);
          await _save(
            context,
            () => ref
                .read(teamDetailProvider(widget.team.id).notifier)
                .createLane(_name.text),
            'teams.admin.lane_saved',
          );
          if (mounted) setState(() => _busy = false);
        },
      ),
    ],
  );
}

class _TeamLeadForm extends ConsumerStatefulWidget {
  const _TeamLeadForm(this.team);
  final TeamDetail team;
  @override
  ConsumerState<_TeamLeadForm> createState() => _TeamLeadFormState();
}

class _TeamLeadFormState extends ConsumerState<_TeamLeadForm> {
  late var _lead = {if (widget.team.leadId.isNotEmpty) widget.team.leadId};
  var _busy = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      DesignLabel(context.tr('teams.admin.lead_body')),
      TmsMemberPicker(
        title: context.tr('teams.new.lead'),
        people: _people(ref),
        selected: _lead,
        multiple: false,
        placeholder: context.tr('teams.new.choose_lead'),
        onChanged: (ids) => setState(() => _lead = ids),
      ),
      TmsButton(
        label: context.tr('teams.admin.lead_save'),
        busy: _busy,
        onPressed: _lead.isEmpty || _lead.first == widget.team.leadId
            ? null
            : () async {
                setState(() => _busy = true);
                await _save(
                  context,
                  () => ref
                      .read(teamDetailProvider(widget.team.id).notifier)
                      .setLead(_lead.first),
                  'teams.admin.lead_saved',
                );
                if (mounted) setState(() => _busy = false);
              },
      ),
    ],
  );
}
