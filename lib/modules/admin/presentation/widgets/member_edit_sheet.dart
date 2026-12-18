import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';

/// The web's user drawer fields: name, phone, job title, location, team
/// and who they report to. The work email can't change here.
Future<void> showMemberEditSheet(BuildContext context, WorkspaceMember m) =>
    designSheet<void>(
      context,
      title: context.tr('admin.edit.title'),
      builder: (_) => _MemberEditForm(member: m),
    );

class _MemberEditForm extends ConsumerStatefulWidget {
  const _MemberEditForm({required this.member});
  final WorkspaceMember member;

  @override
  ConsumerState<_MemberEditForm> createState() => _MemberEditFormState();
}

class _MemberEditFormState extends ConsumerState<_MemberEditForm> {
  late final WorkspaceMember _m = widget.member;
  late final _first = TextEditingController(text: _names.$1);
  late final _last = TextEditingController(text: _names.$2);
  late final _phone = TextEditingController(text: _m.phone);
  late final _title = TextEditingController(text: _m.jobTitle);
  late final _location = TextEditingController(text: _m.location);
  String? _team;
  Set<String>? _manager;
  var _saving = false;
  Object? _error;

  /// The stored name split at the first space.
  (String, String) get _names {
    final name = _m.name == _m.email ? '' : _m.name;
    final at = name.indexOf(' ');
    return at < 0
        ? (name, '')
        : (name.substring(0, at), name.substring(at + 1));
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _phone, _title, _location]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(String? team, Set<String> manager) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(membersProvider.notifier).updatePerson(_m, (
        firstName: _first.text,
        lastName: _last.text,
        jobTitle: _title.text,
        phone: _phone.text,
        location: _location.text,
        teamId: team,
        reportsToId: manager.firstOrNull,
      ));
      if (!mounted) return;
      designToast(context, context.tr('admin.edit.saved'));
      Navigator.pop(context);
    } on PersonEditError catch (error) {
      if (mounted) setState(() => _error = error);
    } on Exception catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final teams = ref.watch(memberTeamsProvider).value ?? const [];
    final members = ref.watch(membersProvider).value ?? const [];
    // Mock data and older rows may know only the names, so match on them.
    final team =
        _team ??
        [
          for (final (id, name) in teams)
            if (id == _m.teamId || (_m.teamId.isEmpty && name == _m.team)) id,
        ].firstOrNull ??
        '';
    final people = [
      for (final p in members)
        if (p.status == MemberStatus.active && p.id != _m.id)
          (
            id: p.personId,
            name: p.name,
            detail: p.jobTitle.isEmpty ? p.email : p.jobTitle,
            photo: p.photo,
          ),
    ];
    final manager =
        _manager ??
        {
          for (final p in members)
            if (p.personId == _m.reportsToId ||
                (_m.reportsToId.isEmpty &&
                    _m.reportsTo.isNotEmpty &&
                    p.name == _m.reportsTo))
              p.personId,
        };
    final me = members.where((p) => p.me).firstOrNull?.personId;
    TmsTextField field(
      String key,
      TextEditingController controller, {
      String? hint,
      TextInputType? keyboard,
    }) => TmsTextField(
      label: c.tr('admin.edit.$key'),
      hint: hint,
      controller: controller,
      enabled: !_saving,
      keyboardType: keyboard,
      textInputAction: TextInputAction.next,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsTextField(
          label: c.tr('admin.edit.first_name'),
          controller: _first,
          markRequired: true,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          errorText: _error == PersonEditError.firstName
              ? c.tr('admin.edit.first_name_required')
              : null,
        ),
        field('last_name', _last),
        TmsTextField(
          label: c.tr('admin.edit.email'),
          initialValue: _m.email,
          enabled: false,
        ),
        field(
          'phone',
          _phone,
          hint: c.tr('admin.edit.phone_hint'),
          keyboard: TextInputType.phone,
        ),
        field('job_title', _title, hint: c.tr('admin.edit.job_title_hint')),
        field('location', _location, hint: c.tr('admin.edit.location_hint')),
        TmsDropdownField<String>(
          label: c.tr('admin.edit.team'),
          value: team,
          options: ['', for (final (id, _) in teams) id],
          format: (id) => id.isEmpty
              ? c.tr('admin.edit.no_team')
              : teams.firstWhere((t) => t.$1 == id).$2,
          onChanged: _saving ? null : (id) => setState(() => _team = id),
        ),
        TmsFormSection(
          label: c.tr('admin.edit.reports_to'),
          helper: c.tr('admin.edit.reports_to_help'),
          child: TmsMemberPicker(
            title: c.tr('admin.edit.reports_to'),
            people: people,
            selected: manager,
            multiple: false,
            placeholder: c.tr('admin.edit.no_manager'),
            meId: me,
            enabled: !_saving,
            onChanged: (ids) => setState(() => _manager = ids),
          ),
        ),
        TmsButton(
          label: c.tr('admin.edit.save'),
          busy: _saving,
          onPressed: _saving
              ? null
              : () => _save(team.isEmpty ? null : team, manager),
        ),
      ],
    );
  }
}
