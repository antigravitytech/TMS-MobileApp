import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../admin/application/admin_controller.dart' show membersProvider;
import '../../../admin/domain/admin.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/teams_controller.dart';
import '../../domain/team.dart';

/// "New team", as on the web: the name, its lead, members and lanes.
/// Answers with the new team, or null when dismissed.
Future<({String id, String name})?> showNewTeamSheet(BuildContext context) =>
    designSheet<({String id, String name})>(
      context,
      title: context.tr('teams.new.title'),
      builder: (_) => const _NewTeamForm(),
    );

class _NewTeamForm extends ConsumerStatefulWidget {
  const _NewTeamForm();

  @override
  ConsumerState<_NewTeamForm> createState() => _NewTeamFormState();
}

class _NewTeamFormState extends ConsumerState<_NewTeamForm> {
  final _name = TextEditingController();
  final _lane = TextEditingController();
  Set<String>? _lead;
  var _members = <String>{};
  final _lanes = <String>[];
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _lane.dispose();
    super.dispose();
  }

  void _addLane() {
    final lane = _lane.text.trim();
    _lane.clear();
    if (lane.isEmpty ||
        _lanes.any((l) => l.toLowerCase() == lane.toLowerCase())) {
      return;
    }
    setState(() => _lanes.add(lane));
  }

  Future<void> _save(List<TmsMember> people, Set<String> lead) async {
    _addLane();
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    TeamPerson? person(String id) => [
      for (final p in people)
        if (p.id == id) (id: p.id, name: p.name),
    ].firstOrNull;
    try {
      final made = await ref.read(newTeamProvider.notifier).create((
        name: _name.text,
        lead: lead.isEmpty ? null : person(lead.first),
        members: [for (final id in _members) ?person(id)],
        lanes: [..._lanes],
      ));
      if (!mounted) return;
      designToast(
        context,
        context.tr('teams.new.created', namedArgs: {'name': made.name}),
      );
      Navigator.pop(context, made);
    } on TeamInputError catch (error) {
      if (mounted) setState(() => _error = error);
    } on Exception catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext c) {
    final saving = ref.watch(newTeamProvider);
    final async = ref.watch(membersProvider);
    final all = async.value ?? const <WorkspaceMember>[];
    final people = [
      for (final m in all)
        if (m.status == MemberStatus.active)
          (
            id: m.personId,
            name: m.name,
            detail: m.jobTitle.isEmpty ? m.email : m.jobTitle,
            photo: m.photo,
          ),
    ];
    final me = all.where((m) => m.me).firstOrNull?.personId;
    // The lead defaults to me, as on the web.
    final lead = _lead ?? {?me};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignLabel(c.tr('teams.new.description')),
        TmsTextField(
          label: c.tr('teams.new.name'),
          hint: c.tr('teams.new.name_hint'),
          controller: _name,
          autofocus: true,
          markRequired: true,
          enabled: !saving,
          textInputAction: TextInputAction.next,
          errorText: _error == TeamInputError.name
              ? c.tr('teams.new.name_required')
              : null,
        ),
        if (async.isLoading && people.isEmpty)
          const LinearProgressIndicator()
        else ...[
          TmsFormSection(
            label: c.tr('teams.new.lead'),
            child: TmsMemberPicker(
              title: c.tr('teams.new.lead'),
              people: people,
              selected: lead,
              multiple: false,
              placeholder: c.tr('teams.new.choose_lead'),
              meId: me,
              enabled: !saving,
              onChanged: (ids) => setState(() => _lead = ids),
            ),
          ),
          TmsFormSection(
            label: c.tr('teams.new.members'),
            child: TmsMemberPicker(
              title: c.tr('teams.new.members'),
              people: people,
              selected: _members,
              placeholder: c.tr('teams.new.add_members'),
              meId: me,
              enabled: !saving,
              onChanged: (ids) => setState(() => _members = ids),
            ),
          ),
        ],
        TmsFormSection(
          label: c.tr('teams.new.lanes'),
          helper: c.tr('teams.new.lanes_hint'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.label,
            children: [
              TmsTextField(
                label: c.tr('teams.new.lanes'),
                hideLabel: true,
                hint: c.tr('teams.new.add_lane'),
                controller: _lane,
                enabled: !saving,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addLane(),
              ),
              if (_lanes.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final lane in _lanes)
                      Semantics(
                        hint: c.tr(
                          'teams.new.remove_lane',
                          namedArgs: {'name': lane},
                        ),
                        child: TmsChip(
                          label: lane,
                          compact: true,
                          trailingIcon: TmsIcons.close,
                          onTap: saving
                              ? null
                              : () => setState(() => _lanes.remove(lane)),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        TmsButton(
          label: c.tr('teams.new.create'),
          busy: saving,
          onPressed: saving ? null : () => _save(people, lead),
        ),
      ],
    );
  }
}
