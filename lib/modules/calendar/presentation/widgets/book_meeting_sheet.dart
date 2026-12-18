import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../../../core/config/environment.dart';
import '../../application/calendar_feed.dart';
import '../../data/calendar_reads.dart';
import '../../application/calendar_controller.dart';
import '../../application/calendar_people.dart';
import '../../domain/calendar_item.dart';
import 'calendar_ui.dart';
import '../../../../shared/widgets/tms_avatar.dart';

part 'meeting_time_sheet.dart';
part 'booking_submission.dart';

const _lengths = [15, 30, 45, 60];

Future<void> showBookMeetingSheet(
  BuildContext context, {
  required DateTime day,
  String? conversationId,
}) => designSheet<void>(
  context,
  title: context.tr('calendar.book.title'),
  builder: (_) => _BookMeeting(day: day, conversationId: conversationId),
);

class _BookMeeting extends ConsumerStatefulWidget {
  const _BookMeeting({required this.day, this.conversationId});
  final String? conversationId;
  final DateTime day;
  @override
  ConsumerState<_BookMeeting> createState() => _BookMeetingState();
}

class _BookMeetingState extends ConsumerState<_BookMeeting> {
  final _people = <String>[];
  final _title = TextEditingController();
  final _link = TextEditingController();
  final _location = TextEditingController();
  final _note = TextEditingController();
  late var _day = _firstDay(widget.day);
  var _minutes = 30;
  DateTime? _slot;
  var _ownTime = false;
  var _busy = false;
  String? _titleError;

  /// Today or later, so a slot can still be booked.
  static DateTime _firstDay(DateTime day) {
    final today = DateUtils.dateOnly(DateTime.now());
    return day.isBefore(today) ? today : DateUtils.dateOnly(day);
  }

  @override
  void dispose() {
    for (final c in [_title, _link, _location, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickOwnTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _slot == null
          ? const TimeOfDay(hour: 10, minute: 0)
          : TimeOfDay.fromDateTime(_slot!),
    );
    if (picked == null) return;
    setState(
      () => _slot = DateTime(
        _day.year,
        _day.month,
        _day.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  void _update(VoidCallback change) => setState(change);
  @override
  Widget build(BuildContext context) {
    final people = ref.watch(calendarPeopleProvider);
    final meetings = ref.watch(meetingsProvider).value ?? const <Meeting>[];
    final everyone = people.value?.people ?? const <String>[];
    final me = people.value?.me;
    final locale = context.locale.toString();
    final first = _people.firstOrNull;
    final busy = [
      for (final m in meetings)
        if (m.organizer == me ||
            m.people.containsKey(me) ||
            _people.any((p) => m.organizer == p || m.people.containsKey(p)))
          m,
    ];
    final live = ref.watch(environmentProvider).isLive;
    final availability = live && first != null && !_ownTime
        ? ref.watch(
            availabilityProvider((
              person: first,
              date: _day,
              minutes: _minutes,
            )),
          )
        : null;
    final slots = live
        ? availability?.value?.slots ?? <DateTime>[]
        : freeSlots(
            _day,
            Duration(minutes: _minutes),
            busy,
            now: DateTime.now(),
          );
    final days = [
      for (var i = 0; i < 14; i++)
        DateUtils.dateOnly(DateTime.now()).add(Duration(days: i)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignLabel(context.tr('calendar.book.desc')),
        TmsFormSection(
          label: context.tr('calendar.book.who'),
          child: people.isLoading
              ? const LinearProgressIndicator()
              : everyone.isEmpty
              ? DesignLabel(context.tr('calendar.book.no_people'))
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final person in everyone)
                      TmsChip(
                        label: person,
                        compact: true,
                        selected: _people.contains(person),
                        leading: TmsAvatar(
                          name: person,
                          photo: people.value?.photos[person],
                          size: 20,
                        ),
                        onTap: () => setState(() {
                          if (!_people.remove(person)) _people.add(person);
                          if (!_ownTime) _slot = null;
                        }),
                      ),
                  ],
                ),
        ),
        TmsFormSection(
          label: context.tr('calendar.book.when'),
          child: TmsChipRow(
            padding: 0,
            children: [
              for (final d in days)
                TmsChip(
                  label: DateFormat('EEE d', locale).format(d),
                  selected: DateUtils.isSameDay(d, _day),
                  onTap: () => setState(() {
                    _day = d;
                    _slot = null;
                  }),
                ),
            ],
          ),
        ),
        TmsFormSection(
          label: context.tr('calendar.book.length'),
          child: DesignChoices(
            items: [
              for (final m in _lengths)
                context.tr('calendar.book.minutes', namedArgs: {'count': '$m'}),
            ],
            selected: _lengths.indexOf(_minutes),
            onChanged: (i) => setState(() {
              _minutes = _lengths[i];
              if (!_ownTime) _slot = null;
            }),
          ),
        ),
        TmsFormSection(
          label: first == null || _ownTime
              ? context.tr('calendar.reminder.time')
              : context.tr(
                  'calendar.book.free_times',
                  namedArgs: {'name': first.split(' ').first},
                ),
          helper: _ownTime
              ? null
              : availability?.error != null
              ? taskErrorMessage(context, availability!.error)
              : availability?.isLoading == true
              ? null
              : _slotHint(
                  context,
                  first,
                  slots,
                  live
                      ? availability?.value?.offDay ?? false
                      : _day.weekday >= DateTime.saturday,
                ),
          child: _ownTime
              ? TmsPickerBox(
                  icon: TmsIcons.clock,
                  text: _slot == null
                      ? context.tr('calendar.book.pick_time')
                      : calendarRange(
                          context,
                          _slot!,
                          _slot!.add(Duration(minutes: _minutes)),
                        ),
                  onTap: _pickOwnTime,
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final interval
                        in availability?.value?.busy ?? const <BusyInterval>[])
                      DesignLabel(
                        [
                          calendarRange(context, interval.start, interval.end),
                          ?interval.label,
                        ].join(' · '),
                      ),
                    if (first != null)
                      for (final s in slots)
                        TmsChip(
                          label: calendarTime(context, s),
                          compact: true,
                          selected: s == _slot,
                          onTap: () => setState(() => _slot = s),
                        ),
                  ],
                ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _ownTime = !_ownTime;
              _slot = null;
            }),
            icon: Icon(_ownTime ? TmsIcons.calendar : TmsIcons.clock, size: 18),
            label: Text(
              context.tr(
                _ownTime ? 'calendar.book.use_slots' : 'calendar.book.own_time',
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(
              label: context.tr('calendar.book.title_label'),
              hint: context.tr('calendar.book.title_hint'),
              controller: _title,
              errorText: _titleError,
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
            ),
            TmsTextField(
              label: context.tr('calendar.book.link_label'),
              hint: context.tr('calendar.book.link_hint'),
              controller: _link,
              keyboardType: TextInputType.url,
            ),
            TmsTextField(
              label: context.tr('calendar.book.location_label'),
              hint: context.tr('calendar.book.location_hint'),
              controller: _location,
            ),
            TmsTextField(
              label: context.tr('calendar.book.note_label'),
              hint: context.tr('calendar.book.note_hint'),
              controller: _note,
            ),
          ],
        ),
        TmsButton(
          label: context.tr('calendar.book.send'),
          busy: _busy,
          trailingIcon: TmsIcons.send,
          onPressed: everyone.isEmpty ? null : _send,
        ),
      ],
    );
  }

  String? _slotHint(
    BuildContext context,
    String? first,
    List<DateTime> slots,
    bool offDay,
  ) {
    if (first == null) return context.tr('calendar.book.pick_person_first');
    if (offDay) {
      return context.tr(
        'calendar.book.day_off',
        namedArgs: {'name': first.split(' ').first},
      );
    }
    if (slots.isEmpty) return context.tr('calendar.book.no_slots');
    return null;
  }
}
