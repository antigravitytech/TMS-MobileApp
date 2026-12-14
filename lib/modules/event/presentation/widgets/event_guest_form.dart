import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_controller.dart';
import '../../application/event_space.dart';
import 'event_errors.dart';

/// The web's Add a guest dialog, or its edit form when [guest] is given.
/// Groups, meals and tables come from the event.
Future<void> showEventGuestForm(
  BuildContext context,
  String workspaceId, {
  WorkspaceRecord? guest,
}) => designSheet<void>(
  context,
  title: context.tr(
    guest == null ? 'event.live.guest_add' : 'event.live.guest_edit',
  ),
  builder: (_) => Consumer(
    builder: (context, ref, _) {
      final provider = eventSpaceProvider(workspaceId);
      return ref
          .watch(provider)
          .when(
            skipLoadingOnRefresh: true,
            loading: () => const Padding(
              padding: EdgeInsets.all(DesignSpace.page),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.item,
              children: [
                DesignLabel(eventErrorMessage(context, error)),
                TmsButton(
                  label: context.tr('workspaces.try_again'),
                  outlined: true,
                  onPressed: () => ref.invalidate(provider),
                ),
              ],
            ),
            data: (state) => _GuestForm(
              workspaceId: workspaceId,
              event: state.snapshot.event,
              tables: state.snapshot.workspace
                  .items(WorkspaceSection.seating)
                  .toList(),
              guest: guest,
            ),
          );
    },
  ),
);

/// The event's text list (`groups`, `meal_options`), blanks dropped.
List<String> eventList(DashboardJson event, String key) => [
  for (final item in event[key] is List ? event[key] as List : const [])
    if (dashboardText(item) case final text when text.isNotEmpty) text,
];

class _GuestForm extends ConsumerStatefulWidget {
  const _GuestForm({
    required this.workspaceId,
    required this.event,
    required this.tables,
    this.guest,
  });

  final String workspaceId;
  final DashboardJson event;
  final List<WorkspaceRecord> tables;
  final WorkspaceRecord? guest;

  @override
  ConsumerState<_GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends ConsumerState<_GuestForm> {
  late final _g = widget.guest;
  late final _name = TextEditingController(text: _g?.title);
  late final _phone = TextEditingController(text: _g?.fields['phone']);
  late final _email = TextEditingController(text: _g?.fields['email']);
  late final _dietary = TextEditingController(text: _g?.fields['dietary']);
  late final _note = TextEditingController(text: _g?.notes);
  final _nameFocus = FocusNode();
  late String _group = _g?.group ?? '';
  late String _meal = _g?.fields['meal'] ?? '';
  late String _table = _g?.fields['tableId'] ?? '';
  late int _seats = _g == null ? 1 : EventView.guestsInParty(_g);
  late bool _vip = _g?.fields['vip'] == 'true';
  Object? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _dietary, _note]) {
      c.dispose();
    }
    _nameFocus.dispose();
    super.dispose();
  }

  /// Saves; with [another] the form clears for the next guest.
  Future<void> _save({bool another = false}) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(eventSpaceProvider(widget.workspaceId).notifier)
          .saveGuest((
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            group: _group,
            seats: _seats,
            meal: _meal,
            tableId: _table,
            dietary: _dietary.text,
            note: _note.text,
            vip: _vip,
          ), existing: _g);
      if (!mounted) return;
      designToast(
        context,
        context.tr(
          _g == null ? 'event.live.guest_added' : 'event.live.guest_saved',
          namedArgs: {'name': _name.text.trim()},
        ),
      );
      if (another) {
        for (final c in [_name, _phone, _email, _dietary, _note]) {
          c.clear();
        }
        setState(() {
          _seats = 1;
          _meal = _table = '';
          _vip = false;
        });
        _nameFocus.requestFocus();
      } else if (ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final busy =
        ref.watch(eventSpaceProvider(widget.workspaceId)).value?.saving == true;
    String? fieldError(EventInputError field) =>
        _error == field ? eventErrorMessage(c, field) : null;
    const own = {
      EventInputError.guestName,
      EventInputError.guestSeats,
      EventInputError.guestEmail,
    };
    // Keep a value the event no longer lists, so editing doesn't drop it.
    List<String> withCurrent(List<String> options, String current) => [
      '',
      ...options,
      if (current.isNotEmpty && !options.contains(current)) current,
    ];
    final groups = withCurrent(eventList(widget.event, 'groups'), _group);
    final meals = withCurrent(eventList(widget.event, 'meal_options'), _meal);
    final tables = {for (final t in widget.tables) t.id: t.title};
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(c.tr('event.live.guest_intro')),
        if (_error case final error? when !own.contains(error))
          Semantics(
            liveRegion: true,
            child: DesignLabel(eventErrorMessage(c, error)),
          ),
        TmsTextField(
          label: c.tr('event.live.guest_name'),
          hint: c.tr('event.live.guest_name_hint'),
          controller: _name,
          focusNode: _nameFocus,
          enabled: !busy,
          autofocus: _g == null,
          markRequired: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: fieldError(EventInputError.guestName),
        ),
        TmsTextField(
          label: c.tr('event.live.guest_phone'),
          hint: '+234…',
          controller: _phone,
          enabled: !busy,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
        ),
        TmsTextField(
          label: c.tr('event.live.guest_email'),
          controller: _email,
          enabled: !busy,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          errorText: fieldError(EventInputError.guestEmail),
        ),
        TmsDropdownField<String>(
          label: c.tr('event.live.guest_group'),
          value: _group,
          options: groups,
          format: (g) => g.isEmpty ? c.tr('event.live.no_group') : g,
          onChanged: busy ? null : (g) => setState(() => _group = g),
        ),
        TmsFormSection(
          label: c.tr('event.live.guest_seats'),
          helper: fieldError(EventInputError.guestSeats),
          child: Row(
            spacing: DesignSpace.item,
            children: [
              IconButton.outlined(
                tooltip: c.tr('event.live.seats_less'),
                onPressed: busy || _seats <= 1
                    ? null
                    : () => setState(() => _seats--),
                icon: const Icon(TmsIcons.minus, size: 16),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '$_seats',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: c.tr('event.live.seats_more'),
                onPressed: busy || _seats >= 100
                    ? null
                    : () => setState(() => _seats++),
                icon: const Icon(TmsIcons.add, size: 16),
              ),
            ],
          ),
        ),
        TmsDropdownField<String>(
          label: c.tr('event.live.guest_meal'),
          value: _meal,
          options: meals,
          format: (m) => m.isEmpty ? c.tr('event.live.no_meal') : m,
          onChanged: busy ? null : (m) => setState(() => _meal = m),
        ),
        TmsDropdownField<String>(
          label: c.tr('event.live.guest_table'),
          value: tables.containsKey(_table) ? _table : '',
          options: ['', ...tables.keys],
          format: (id) => tables[id] ?? c.tr('event.no_table'),
          onChanged: busy ? null : (id) => setState(() => _table = id),
        ),
        TmsTextField(
          label: c.tr('event.live.guest_dietary'),
          hint: c.tr('event.live.guest_dietary_hint'),
          controller: _dietary,
          enabled: !busy,
        ),
        TmsTextField(
          label: c.tr('event.live.note'),
          controller: _note,
          enabled: !busy,
          minLines: 2,
          maxLines: 4,
        ),
        CheckboxListTile(
          value: _vip,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: busy ? null : (on) => setState(() => _vip = on == true),
          title: Row(
            spacing: 8,
            children: [
              const Icon(TmsIcons.star, size: 18, color: DesignColor.amber),
              Text(c.tr('event.live.guest_vip')),
            ],
          ),
        ),
        if (_g == null)
          TmsButton(
            label: c.tr('event.live.guest_save_another'),
            outlined: true,
            onPressed: busy ? null : () => _save(another: true),
          ),
        TmsButton(
          label: c.tr('event.live.guest_save'),
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
  }
}
