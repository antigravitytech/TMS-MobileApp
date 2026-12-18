import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../workspace/presentation/widgets/workspace_ui.dart';
import '../../../core/config/environment.dart';
import '../application/calendar_feed.dart';
import '../application/calendar_controller.dart';
import '../application/calendar_people.dart';
import '../data/meetings_repository.dart';
import '../domain/calendar_item.dart';
import 'widgets/book_meeting_sheet.dart';
import 'widgets/calendar_details.dart';
import 'widgets/calendar_ui.dart';
import 'widgets/reminder_sheet.dart';
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/calendar_grid.dart';
part 'widgets/calendar_agenda.dart';

enum _View { month, week }

/// My calendar: everything with a date on it, from every feature.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, this.meetingId});
  final String? meetingId;
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  var _view = _View.month;
  var _selected = DateUtils.dateOnly(DateTime.now());
  late var _focus = DateTime(_selected.year, _selected.month);

  /// Kinds to show; empty shows them all.
  final _only = <CalendarKind>{};

  @override
  void initState() {
    super.initState();
    if (widget.meetingId case final id? when id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showCalendarDetails(
            context,
            CalendarItem(
              id: id,
              recordId: id,
              kind: CalendarKind.meeting,
              title: '',
              start: _selected,
            ),
          );
        }
      });
    }
  }

  void _move(int step) => setState(() {
    if (_view == _View.month) {
      _focus = DateTime(_focus.year, _focus.month + step);
      _selected = DateTime(_focus.year, _focus.month);
      final today = DateUtils.dateOnly(DateTime.now());
      if (today.year == _focus.year && today.month == _focus.month) {
        _selected = today;
      }
    } else {
      _selected = _selected.add(Duration(days: 7 * step));
      _focus = DateTime(_selected.year, _selected.month);
    }
  });

  void _today() => setState(() {
    _selected = DateUtils.dateOnly(DateTime.now());
    _focus = DateTime(_selected.year, _selected.month);
  });

  void _select(DateTime day) => setState(() {
    _selected = day;
    _focus = DateTime(day.year, day.month);
  });

  void _toggle(CalendarKind? kind) => setState(() {
    if (kind == null) return _only.clear();
    if (!_only.remove(kind)) _only.add(kind);
    if (_only.length == CalendarKind.values.length) _only.clear();
  });

  Future<void> _new() async {
    final supported = ref.read(meetingsRepositoryProvider).supported;
    final choice = await designSheet<CalendarKind>(
      context,
      title: context.tr('calendar.new'),
      builder: (sheet) => DesignSection(
        children: [
          if (supported)
            DesignTile(
              title: context.tr('calendar.book.title'),
              subtitle: context.tr('calendar.book.desc'),
              leading: const CalendarKindBadge(CalendarKind.meeting),
              onTap: () => Navigator.pop(sheet, CalendarKind.meeting),
            ),
          DesignTile(
            title: context.tr('calendar.reminder.title'),
            subtitle: context.tr('calendar.reminder.desc'),
            leading: const CalendarKindBadge(CalendarKind.reminder),
            onTap: () => Navigator.pop(sheet, CalendarKind.reminder),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == CalendarKind.meeting) {
      await showBookMeetingSheet(context, day: _selected);
    } else {
      await showReminderSheet(context, day: _selected);
    }
  }

  Future<void> _answer(Meeting meeting, MeetingResponse response) async {
    try {
      await ref.read(meetingsProvider.notifier).respond(meeting, response);
      if (!mounted) return;
      designToast(
        context,
        context.tr(
          response == MeetingResponse.accepted
              ? 'calendar.meeting.accepted'
              : 'calendar.meeting.declined_toast',
        ),
      );
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(environmentProvider).isLive;
    final feed = live ? ref.watch(calendarFeedProvider(_focus)) : null;
    final data = feed == null
        ? ref.watch(calendarItemsProvider)
        : (items: feed.value ?? <CalendarItem>[], loading: feed.isLoading);
    final meetings = ref.watch(meetingsProvider);
    final me = ref.watch(calendarPeopleProvider).value?.me;
    final shown = [
      for (final item in data.items)
        if (_only.isEmpty || _only.contains(item.kind)) item,
    ];
    final requests = [
      for (final m in meetings.value ?? const <Meeting>[])
        if ((m.canResolve ?? false) ||
            ((m.canRespond ?? (m.organizer != me)) &&
                (m.myResponse ?? m.people[me]) == MeetingResponse.pending &&
                m.proposal == null &&
                !m.cancelled &&
                m.end.isAfter(DateTime.now())))
          m,
    ];
    final day = [
      for (final item in shown)
        if (item.on(_selected)) item,
    ];
    final locale = context.locale.toString();
    return DesignPage(
      title: context.tr('calendar.title'),
      subtitle: context.tr('calendar.subtitle'),
      subtitleBelow: true,
      actions: [
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: DesignColor.purple,
              foregroundColor: DesignColor.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            tooltip: context.tr('calendar.new'),
            icon: const Icon(TmsIcons.add, size: 24),
            onPressed: _new,
          ),
        ),
      ],
      children: [
        if (feed?.error case final error?)
          DesignLabel(taskErrorMessage(context, error)),
        if (meetings.error case final error?)
          DesignLabel(taskErrorMessage(context, error)),
        if (requests.isNotEmpty)
          _Requests(
            meetings: requests,
            onOpen: (m) => showCalendarDetails(
              context,
              CalendarItem(
                id: m.id,
                kind: CalendarKind.meeting,
                title: m.title,
                start: m.start,
                meeting: m,
              ),
            ),
            onAnswer: _answer,
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                _view == _View.month
                    ? DateFormat('MMMM y', locale).format(_focus)
                    : DateFormat('MMMM y', locale).format(_selected),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                ),
              ),
            ),
            KitIconButton(
              icon: TmsIcons.chevronBack,
              tooltip: context.tr('calendar.prev'),
              onPressed: () => _move(-1),
            ),
            const SizedBox(width: 6),
            TmsChip(
              label: context.tr('calendar.today'),
              compact: true,
              onTap: _today,
            ),
            const SizedBox(width: 6),
            KitIconButton(
              icon: TmsIcons.chevronNext,
              tooltip: context.tr('calendar.next'),
              onPressed: () => _move(1),
            ),
          ],
        ),
        KitSegment<_View>(
          values: _View.values,
          selected: _view,
          label: (v) => context.tr('calendar.views.${v.name}'),
          onChanged: (v) => setState(() => _view = v),
        ),
        _Filters(items: data.items, only: _only, onToggle: _toggle),
        DesignCard(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
          child: AnimatedSwitcher(
            duration: DesignMotion.duration(context, DesignMotion.fast),
            child: _view == _View.month
                ? _MonthGrid(
                    key: ValueKey('m${_focus.year}-${_focus.month}'),
                    month: _focus,
                    selected: _selected,
                    items: shown,
                    onSelect: _select,
                    onSwipe: _move,
                  )
                : _WeekStrip(
                    key: ValueKey('w$_selected'),
                    selected: _selected,
                    items: shown,
                    onSelect: _select,
                    onSwipe: _move,
                  ),
          ),
        ),
        _Agenda(
          day: _selected,
          items: day,
          loading: data.loading && data.items.isEmpty,
          onAdd: _new,
        ),
      ],
    );
  }
}
