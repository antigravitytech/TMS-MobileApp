import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/church_services.dart';
import '../../domain/church_care.dart';
import 'church_feedback.dart';

/// The glyph for a unit's `icon`, as the web names them.
IconData churchUnitIcon(String? icon) => switch (icon) {
  'Music' => TmsIcons.microphone,
  'HandHeart' => TmsIcons.heart,
  'Baby' => TmsIcons.smile,
  'Video' => TmsIcons.movie,
  'HeartHandshake' => TmsIcons.handshake,
  'Megaphone' => TmsIcons.announcement,
  'BookOpen' => TmsIcons.book,
  'Camera' => TmsIcons.camera,
  'Shield' => TmsIcons.shield,
  _ => TmsIcons.sparkles,
};

/// Adds a unit, or edits [unit]: name, icon, what it does and when it meets.
Future<void> showChurchUnitForm(
  BuildContext context,
  String workspaceId, [
  ChurchUnit? unit,
]) => designSheet<void>(
  context,
  title: context.tr(
    unit == null ? 'workspaces.sections.units.add' : 'church.live.edit_unit',
  ),
  builder: (_) => _UnitForm(workspaceId: workspaceId, unit: unit),
);

/// Posts an announcement to [unit], optionally urgent.
Future<void> showUnitNoticeForm(
  BuildContext context,
  String workspaceId,
  ChurchUnit unit,
) => designSheet<void>(
  context,
  title: context.tr('church.live.post_notice'),
  builder: (_) => _UnitNoticeForm(workspaceId: workspaceId, unit: unit),
);

/// Adds a duty to [unit]'s rota: what, when and who.
Future<void> showUnitDutyForm(
  BuildContext context,
  String workspaceId,
  ChurchUnit unit,
) => designSheet<void>(
  context,
  title: context.tr('church.live.add_duty'),
  builder: (_) => _UnitDutyForm(workspaceId: workspaceId, unit: unit),
);

/// Picks [unit]'s leader and members.
Future<void> showUnitMembersForm(
  BuildContext context,
  String workspaceId,
  ChurchUnit unit,
) => designSheet<void>(
  context,
  title: unit.name,
  builder: (_) => _UnitMembersForm(workspaceId: workspaceId, unit: unit),
);

class _UnitForm extends ConsumerStatefulWidget {
  const _UnitForm({required this.workspaceId, this.unit});
  final String workspaceId;
  final ChurchUnit? unit;
  @override
  ConsumerState<_UnitForm> createState() => _UnitFormState();
}

class _UnitFormState extends ChurchFormState<_UnitForm> {
  @override
  String get workspaceId => widget.workspaceId;
  late final _u = widget.unit;
  late final _name = TextEditingController(text: _u?.name);
  late final _about = TextEditingController(text: _u?.description);
  late final _meets = TextEditingController(text: _u?.meets);
  late String _icon = _u?.icon ?? 'Sparkles';

  @override
  void dispose() {
    for (final c in [_name, _about, _meets]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      TmsTextField(
        label: context.tr('church.live.unit_name'),
        hint: context.tr('church.live.unit_name_hint'),
        controller: _name,
        enabled: !busy,
        markRequired: true,
        autofocus: _u == null,
      ),
      TmsFormSection(
        label: context.tr('church.live.unit_icon'),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final icon in churchUnitIcons)
              TmsChip(
                label: context.tr('church.unit_icons.$icon'),
                icon: churchUnitIcon(icon),
                selected: icon == _icon,
                onTap: () => setState(() => _icon = icon),
              ),
          ],
        ),
      ),
      TmsTextField(
        label: context.tr('church.live.unit_about'),
        controller: _about,
        enabled: !busy,
        minLines: 2,
        maxLines: 4,
      ),
      TmsTextField(
        label: context.tr('church.live.meets'),
        hint: context.tr('church.live.meets_hint'),
        controller: _meets,
        enabled: !busy,
      ),
    ],
    'workspaces.save',
    () => submit(
      () => space.saveUnit(
        existing: _u,
        name: _name.text,
        icon: _icon,
        description: _about.text,
        meets: _meets.text,
      ),
      'church.live.unit_saved',
    ),
  );
}

class _UnitNoticeForm extends ConsumerStatefulWidget {
  const _UnitNoticeForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitNoticeForm> createState() => _UnitNoticeFormState();
}

class _UnitNoticeFormState extends ChurchFormState<_UnitNoticeForm> {
  @override
  String get workspaceId => widget.workspaceId;
  final _text = TextEditingController();
  var _urgent = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      TmsTextField(
        label: context.tr('church.live.notice'),
        hint: context.tr('church.live.unit_notice_hint'),
        controller: _text,
        enabled: !busy,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TmsChip(
          label: context.tr('church.live.urgent'),
          icon: TmsIcons.warning,
          color: _urgent ? DesignColor.red : null,
          selected: _urgent,
          onTap: () => setState(() => _urgent = !_urgent),
        ),
      ),
    ],
    'specials.post',
    () => submit(
      () => space.postUnitNotice(widget.unit, _text.text, _urgent),
      'church.live.unit_notice_posted',
    ),
  );
}

class _UnitDutyForm extends ConsumerStatefulWidget {
  const _UnitDutyForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitDutyForm> createState() => _UnitDutyFormState();
}

class _UnitDutyFormState extends ChurchFormState<_UnitDutyForm> {
  @override
  String get workspaceId => widget.workspaceId;
  final _duty = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _person;

  @override
  void dispose() {
    _duty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => form(
    [
      TmsTextField(
        label: context.tr('church.live.duty'),
        hint: context.tr('church.live.duty_hint'),
        controller: _duty,
        enabled: !busy,
        markRequired: true,
        autofocus: true,
      ),
      TmsFormSection(
        label: context.tr('church.live.date'),
        child: ChurchDateBox(
          date: _date,
          enabled: !busy,
          onChanged: (day) => setState(() => _date = day),
        ),
      ),
      TmsFormSection(
        label: context.tr('church.live.who'),
        child: TmsMemberPicker(
          title: context.tr('church.live.who'),
          people: [
            for (final m in churchPickerMembers(ref, workspaceId))
              if (widget.unit.memberIds.isEmpty ||
                  widget.unit.memberIds.contains(m.id))
                m,
          ],
          multiple: false,
          enabled: !busy,
          placeholder: context.tr('church.live.anyone'),
          selected: {?_person},
          onChanged: (ids) => setState(() => _person = ids.firstOrNull),
        ),
      ),
    ],
    'workspaces.save',
    () => submit(
      () => space.addDuty(
        widget.unit,
        date: _date,
        duty: _duty.text,
        personId: _person,
      ),
      'church.live.duty_added',
    ),
  );
}

class _UnitMembersForm extends ConsumerStatefulWidget {
  const _UnitMembersForm({required this.workspaceId, required this.unit});
  final String workspaceId;
  final ChurchUnit unit;
  @override
  ConsumerState<_UnitMembersForm> createState() => _UnitMembersFormState();
}

class _UnitMembersFormState extends ChurchFormState<_UnitMembersForm> {
  @override
  String get workspaceId => widget.workspaceId;
  late Set<String> _members = {...widget.unit.memberIds};
  late String? _leader = widget.unit.leaderId;

  @override
  Widget build(BuildContext context) {
    final people = churchPickerMembers(ref, workspaceId);
    return form(
      [
        TmsFormSection(
          label: context.tr('church.live.leader'),
          child: TmsMemberPicker(
            title: context.tr('church.live.leader'),
            people: people,
            multiple: false,
            enabled: !busy,
            placeholder: context.tr('church.live.pick_leader'),
            selected: {?_leader},
            onChanged: (ids) => setState(() {
              _leader = ids.firstOrNull;
              if (_leader case final leader?) _members = {..._members, leader};
            }),
          ),
        ),
        TmsFormSection(
          label: context.tr('church.live.unit_members'),
          helper: context.tr('church.live.unit_members_hint'),
          child: TmsMemberPicker(
            title: context.tr('church.live.unit_members'),
            people: people,
            enabled: !busy,
            selected: _members,
            onChanged: (ids) => setState(() => _members = ids),
          ),
        ),
      ],
      'workspaces.save',
      () => submit(
        () => space.setUnitMembers(widget.unit, _leader, _members.toList()),
      ),
    );
  }
}
