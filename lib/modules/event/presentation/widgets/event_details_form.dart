import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../application/event_space.dart';
import 'event_errors.dart';

export 'event_errors.dart';

/// Edits the event's details, as the web's details dialog does. Loads the
/// event first when opened from Home.
Future<void> showEventDetailsForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('event.live.edit_details'),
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
                data: (state) => _DetailsForm(
                  workspaceId: workspaceId,
                  event: state.snapshot.event,
                ),
              );
        },
      ),
    );

class _DetailsForm extends ConsumerStatefulWidget {
  const _DetailsForm({required this.workspaceId, required this.event});
  final String workspaceId;
  final DashboardJson event;
  @override
  ConsumerState<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<_DetailsForm> {
  late final _e = widget.event;
  String _list(String key) => (_e[key] is List ? _e[key] as List : const [])
      .map((item) => dashboardText(item))
      .where((item) => item.isNotEmpty)
      .join(', ');
  late final _fields = {
    for (final key in [
      'name',
      'hosts',
      'tagline',
      'start_time',
      'venue',
      'address',
      'dress_code',
      'description',
      'gift_note',
    ])
      key: TextEditingController(text: dashboardText(_e[key])),
    'meal_options': TextEditingController(text: _list('meal_options')),
    'groups': TextEditingController(text: _list('groups')),
    'capacity': TextEditingController(
      text: dashboardInteger(_e['capacity']) == 0
          ? ''
          : '${dashboardInteger(_e['capacity'])}',
    ),
    'budget': TextEditingController(
      text: switch (dashboardKobo(_e['budget'])) {
        0 => '',
        final kobo => (kobo / 100).toStringAsFixed(kobo % 100 == 0 ? 0 : 2),
      },
    ),
  };
  late final _faqs = [
    for (final faq in dashboardRows(_e['faqs']))
      (
        TextEditingController(text: dashboardText(faq['q'])),
        TextEditingController(text: dashboardText(faq['a'])),
      ),
  ];
  late DateTime? _date = dashboardDate(_e['date']);
  late DateTime? _deadline = dashboardDate(_e['rsvp_deadline']);
  late bool _rsvpOpen = _e['rsvp_open'] != false;
  Object? _error;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    for (final (q, a) in _faqs) {
      q.dispose();
      a.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    String v(String key) => _fields[key]!.text;
    try {
      await ref
          .read(eventSpaceProvider(widget.workspaceId).notifier)
          .updateDetails(
            name: v('name'),
            hosts: v('hosts'),
            date: _date,
            startTime: v('start_time'),
            venue: v('venue'),
            address: v('address'),
            dressCode: v('dress_code'),
            capacity: v('capacity'),
            budget: v('budget'),
            rsvpDeadline: _deadline,
            description: v('description'),
            tagline: v('tagline'),
            mealOptions: v('meal_options'),
            groups: v('groups'),
            giftNote: v('gift_note'),
            faqs: [for (final (q, a) in _faqs) (q.text, a.text)],
            rsvpOpen: _rsvpOpen,
          );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('event.live.details_saved'));
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _pick(DateTime? current, ValueChanged<DateTime> set) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateUtils.dateOnly(DateTime.now()),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (picked != null) setState(() => set(picked));
  }

  @override
  Widget build(BuildContext c) {
    final busy =
        ref.watch(eventSpaceProvider(widget.workspaceId)).value?.saving == true;
    final locale = c.locale.toString();
    String? fieldError(EventInputError field) =>
        _error == field ? eventErrorMessage(c, field) : null;
    Widget field(
      String key,
      String label, {
      TextInputType? keyboard,
      String? hint,
      EventInputError? error,
      int lines = 1,
    }) => TmsTextField(
      label: c.tr(label),
      hint: hint == null ? null : c.tr(hint),
      controller: _fields[key],
      enabled: !busy,
      keyboardType: keyboard,
      markRequired: key == 'name',
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 2,
      errorText: error == null ? null : fieldError(error),
    );
    Widget day(String label, DateTime? value, ValueChanged<DateTime> set) =>
        TmsFormSection(
          label: c.tr(label),
          child: TmsPickerBox(
            icon: TmsIcons.calendar,
            text: value == null
                ? c.tr('event.live.no_date')
                : DateFormat.yMMMd(locale).format(value),
            onTap: () {
              if (!busy) _pick(value, set);
            },
          ),
        );
    const own = {
      EventInputError.name,
      EventInputError.time,
      EventInputError.capacity,
      EventInputError.budget,
    };
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(c.tr('event.live.details_intro')),
        if (_error case final error? when !own.contains(error))
          Semantics(
            liveRegion: true,
            child: DesignLabel(eventErrorMessage(c, error)),
          ),
        field('name', 'workspaces.event_name', error: EventInputError.name),
        field('hosts', 'event.live.hosts'),
        field('tagline', 'event.live.tagline'),
        day('event.live.date', _date, (d) => _date = d),
        field(
          'start_time',
          'event.live.start_time',
          hint: 'event.live.time_hint',
          error: EventInputError.time,
        ),
        field('venue', 'workspaces.venue'),
        field('address', 'event.live.address'),
        field('dress_code', 'event.live.dress_code'),
        day('event.live.rsvp_by', _deadline, (d) => _deadline = d),
        field(
          'capacity',
          'workspaces.capacity',
          keyboard: TextInputType.number,
          error: EventInputError.capacity,
        ),
        field(
          'budget',
          'workspaces.budget_ngn',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          error: EventInputError.budget,
        ),
        field('description', 'event.live.about', lines: 2),
        field(
          'meal_options',
          'event.live.meal_options',
          hint: 'event.live.commas',
        ),
        field('groups', 'event.live.groups', hint: 'event.live.commas'),
        field('gift_note', 'event.live.gift_note'),
        TmsFormSection(
          label: c.tr('event.live.faqs'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.item,
            children: [
              for (final (index, (q, a)) in _faqs.indexed)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Expanded(
                      child: Column(
                        spacing: 8,
                        children: [
                          TmsTextField(
                            label: c.tr('event.live.faq_q'),
                            hideLabel: true,
                            hint: c.tr('event.live.faq_q'),
                            controller: q,
                            enabled: !busy,
                          ),
                          TmsTextField(
                            label: c.tr('event.live.faq_a'),
                            hideLabel: true,
                            hint: c.tr('event.live.faq_a'),
                            controller: a,
                            enabled: !busy,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: c.tr('workspaces.remove'),
                      icon: const Icon(TmsIcons.close, size: 16),
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              final (q, a) = _faqs.removeAt(index);
                              q.dispose();
                              a.dispose();
                            }),
                    ),
                  ],
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => setState(
                          () => _faqs.add((
                            TextEditingController(),
                            TextEditingController(),
                          )),
                        ),
                  icon: const Icon(TmsIcons.add, size: 16),
                  label: Text(c.tr('event.live.add_faq')),
                ),
              ),
            ],
          ),
        ),
        SwitchListTile.adaptive(
          value: _rsvpOpen,
          contentPadding: EdgeInsets.zero,
          title: Text(c.tr('event.live.rsvp_open_link')),
          onChanged: busy ? null : (on) => setState(() => _rsvpOpen = on),
        ),
        TmsButton(
          label: c.tr('event.live.save_details'),
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
  }
}
