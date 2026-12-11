import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/church_services.dart';
import '../../domain/church_service.dart';
import 'church_feedback.dart';

/// Schedules a service, or edits [service]: name, day, time, venue,
/// minister, theme and Bible reading.
Future<void> showChurchServiceForm(
  BuildContext context,
  String workspaceId, {
  ChurchService? service,
}) => designSheet<void>(
  context,
  title: context.tr(
    service == null ? 'church.live.schedule_service' : 'church.live.edit',
  ),
  builder: (_) => _ServiceForm(workspaceId: workspaceId, service: service),
);

/// Edits who serves in which role on [service].
Future<void> showChurchRosterForm(
  BuildContext context,
  String workspaceId,
  ChurchService service,
) => designSheet<void>(
  context,
  title: context.tr('church.live.roster'),
  builder: (_) => _RosterForm(workspaceId: workspaceId, service: service),
);

class _ServiceForm extends ConsumerStatefulWidget {
  const _ServiceForm({required this.workspaceId, this.service});
  final String workspaceId;
  final ChurchService? service;
  @override
  ConsumerState<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends ConsumerState<_ServiceForm> {
  late final _s = widget.service;
  late final _title = TextEditingController(text: _s?.title);
  late final _venue = TextEditingController(text: _s?.venue);
  late final _minister = TextEditingController(text: _s?.minister);
  late final _theme = TextEditingController(text: _s?.theme);
  late final _scripture = TextEditingController(text: _s?.scripture);
  late DateTime _date = _s?.date ?? DateUtils.dateOnly(DateTime.now());
  late String _time = _s?.time ?? '';
  Object? _error;

  @override
  void dispose() {
    for (final c in [_title, _venue, _minister, _theme, _scripture]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = _time.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts.length == 2
          ? TimeOfDay(
              hour: int.tryParse(parts[0]) ?? 9,
              minute: int.tryParse(parts[1]) ?? 0,
            )
          : const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _time = '${two(picked.hour)}:${two(picked.minute)}');
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(churchServicesProvider(widget.workspaceId).notifier)
          .saveService(
            id: _s?.id,
            title: _title.text,
            date: _date,
            time: _time,
            venue: _venue.text,
            minister: _minister.text,
            theme: _theme.text,
            scripture: _scripture.text,
          );
      if (!mounted) return;
      designToast(context, context.tr('church.live.service_saved'));
      Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    final locale = context.locale.toString();
    final clock = _time.split(':');
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?switch (_error) {
          final error? => ChurchFormError(error),
          null => null,
        },
        TmsTextField(
          label: context.tr('church.live.service_title'),
          hint: context.tr('church.live.service_title_hint'),
          controller: _title,
          enabled: !busy,
          markRequired: true,
          autofocus: _s == null,
        ),
        Row(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TmsFormSection(
                label: context.tr('church.live.date'),
                child: ChurchDateBox(
                  date: _date,
                  enabled: !busy,
                  onChanged: (day) => setState(() => _date = day),
                ),
              ),
            ),
            Expanded(
              child: TmsFormSection(
                label: context.tr('church.live.time'),
                child: TmsPickerBox(
                  icon: TmsIcons.clock,
                  text: clock.length == 2
                      ? DateFormat.jm(locale).format(
                          DateTime(
                            2000,
                            1,
                            1,
                            int.tryParse(clock[0]) ?? 0,
                            int.tryParse(clock[1]) ?? 0,
                          ),
                        )
                      : context.tr('church.live.pick_time'),
                  onTap: busy ? () {} : _pickTime,
                ),
              ),
            ),
          ],
        ),
        TmsTextField(
          label: context.tr('church.live.venue'),
          hint: context.tr('church.live.venue_hint'),
          controller: _venue,
          enabled: !busy,
        ),
        TmsTextField(
          label: context.tr('church.live.minister'),
          controller: _minister,
          enabled: !busy,
        ),
        TmsTextField(
          label: context.tr('church.live.theme'),
          controller: _theme,
          enabled: !busy,
        ),
        TmsTextField(
          label: context.tr('workspaces.fields.scripture'),
          hint: context.tr('church.live.scripture_hint'),
          controller: _scripture,
          enabled: !busy,
        ),
        TmsButton(
          label: context.tr('workspaces.save'),
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
  }
}

class _RosterForm extends ConsumerStatefulWidget {
  const _RosterForm({required this.workspaceId, required this.service});
  final String workspaceId;
  final ChurchService service;
  @override
  ConsumerState<_RosterForm> createState() => _RosterFormState();
}

typedef _Slot = (TextEditingController, String?, TextEditingController);

class _RosterFormState extends ConsumerState<_RosterForm> {
  late final List<_Slot> _rows = [
    for (final slot in widget.service.roster)
      (
        TextEditingController(text: slot.role),
        slot.personId,
        TextEditingController(text: slot.name),
      ),
  ];
  Object? _error;

  @override
  void dispose() {
    for (final (role, _, name) in _rows) {
      role.dispose();
      name.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(churchServicesProvider(widget.workspaceId).notifier)
          .setRoster(widget.service.id, [
            for (final (role, person, name) in _rows)
              (role: role.text, personId: person, name: name.text),
          ]);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy =
        ref.watch(churchServicesProvider(widget.workspaceId)).value?.saving ==
        true;
    final people = churchPickerMembers(ref, widget.workspaceId);
    return Column(
      spacing: DesignSpace.item,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?switch (_error) {
          final error? => ChurchFormError(error),
          null => null,
        },
        DesignLabel(context.tr('church.live.roster_hint')),
        for (final (i, (role, person, name)) in _rows.indexed)
          KitCard(
            child: Column(
              spacing: DesignSpace.item,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TmsTextField(
                        label: context.tr('church.live.role'),
                        hint: context.tr('church.live.role_hint'),
                        controller: role,
                        enabled: !busy,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('workspaces.remove'),
                      icon: const Icon(TmsIcons.delete, size: 18),
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              final removed = _rows.removeAt(i);
                              removed.$1.dispose();
                              removed.$3.dispose();
                            }),
                    ),
                  ],
                ),
                TmsFormSection(
                  label: context.tr('church.live.member'),
                  child: TmsMemberPicker(
                    title: context.tr('church.live.member'),
                    people: people,
                    multiple: false,
                    enabled: !busy,
                    placeholder: context.tr('church.live.pick_someone'),
                    selected: {?person},
                    onChanged: (ids) => setState(
                      () => _rows[i] = (role, ids.firstOrNull, name),
                    ),
                  ),
                ),
                if (person == null)
                  TmsTextField(
                    label: context.tr('church.live.not_a_member'),
                    controller: name,
                    enabled: !busy,
                  ),
              ],
            ),
          ),
        DesignButton(
          context.tr('church.live.add_role'),
          secondary: true,
          onPressed: busy
              ? null
              : () => setState(
                  () => _rows.add((
                    TextEditingController(),
                    null,
                    TextEditingController(),
                  )),
                ),
        ),
        TmsButton(
          label: context.tr('workspaces.save'),
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
  }
}
