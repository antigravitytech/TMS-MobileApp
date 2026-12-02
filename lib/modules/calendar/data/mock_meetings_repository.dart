import '../domain/calendar_item.dart';
import 'meetings_repository.dart';

/// Meetings kept in memory per workspace, seeded relative to today with the
/// workspace's own people. Makes no network requests.
class MockMeetingsRepository implements MeetingsRepository {
  MockMeetingsRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _byScope = <String, List<Meeting>>{};
  var _next = 1;

  @override
  bool get supported => true;

  List<Meeting> _store(CalendarPeople people) =>
      _byScope.putIfAbsent(people.scope, () => _seed(people));

  List<Meeting> _seed(CalendarPeople people) {
    final others = people.people.where((p) => p != people.me).toList();
    if (others.isEmpty) return [];
    String at(int i) => others[i % others.length];
    final now = _clock();
    // Working days only, stepping away from today past any weekend.
    DateTime day(int offset, int hour, [int minute = 0]) {
      var date = DateTime(now.year, now.month, now.day + offset, hour, minute);
      final step = offset < 0 ? -1 : 1;
      while (date.weekday >= DateTime.saturday) {
        date = DateTime(date.year, date.month, date.day + step, hour, minute);
      }
      return date;
    }

    Meeting meeting(
      String title,
      DateTime start,
      int minutes,
      String organizer,
      Map<String, MeetingResponse> people, {
      String location = '',
      String link = '',
      String note = '',
    }) => Meeting(
      id: 'mt-${_next++}',
      title: title,
      start: start,
      end: start.add(Duration(minutes: minutes)),
      organizer: organizer,
      people: people,
      location: location,
      link: link,
      note: note,
    );
    final me = people.me;
    return [
      meeting(
        'Kick-off call',
        day(-2, 9, 30),
        30,
        me,
        {at(0): MeetingResponse.accepted},
        link: 'https://meet.google.com/abc-defg-hij',
      ),
      meeting('Weekly check-in', day(1, 10), 30, me, {
        at(1): MeetingResponse.accepted,
      }, location: 'Board room'),
      // Waiting for my answer, so it shows as a request.
      meeting(
        'Quarter plan review',
        day(2, 14),
        60,
        at(0),
        {me: MeetingResponse.pending, at(2): MeetingResponse.accepted},
        note: 'Bring the numbers from last quarter.',
        link: 'https://meet.google.com/qrt-plan-rev',
      ),
      meeting('Design walkthrough', day(3, 11), 60, at(3), {
        me: MeetingResponse.accepted,
      }, location: 'Studio'),
    ];
  }

  Meeting _put(CalendarPeople people, Meeting updated) {
    final list = _store(people);
    final i = list.indexWhere((m) => m.id == updated.id);
    if (i >= 0) list[i] = updated;
    return updated;
  }

  @override
  Future<List<Meeting>> list(CalendarPeople people) async =>
      List.unmodifiable(_store(people));

  @override
  Future<Meeting> book(
    CalendarPeople people,
    MeetingDraft draft, {
    String? conversationId,
  }) async {
    final meeting = Meeting(
      id: 'mt-${_next++}',
      title: draft.title,
      start: draft.start,
      end: draft.end,
      organizer: people.me,
      people: {for (final p in draft.people) p: MeetingResponse.pending},
      location: draft.location,
      link: draft.link,
      note: draft.note,
    );
    _store(people).add(meeting);
    return meeting;
  }

  @override
  Future<Meeting> respond(
    CalendarPeople people,
    Meeting meeting,
    MeetingResponse response,
  ) async => _put(
    people,
    meeting.copyWith(people: {...meeting.people, people.me: response}),
  );

  @override
  Future<Meeting> suggest(
    CalendarPeople people,
    Meeting meeting, {
    required DateTime start,
    required DateTime end,
    required String note,
  }) async => _put(
    people,
    meeting.copyWith(
      proposal: () => (by: people.me, start: start, end: end, note: note),
    ),
  );

  @override
  Future<Meeting> resolveProposal(
    CalendarPeople people,
    Meeting meeting, {
    required bool accept,
  }) async {
    final proposal = meeting.proposal;
    if (proposal == null || !accept) {
      return _put(people, meeting.copyWith(proposal: () => null));
    }
    return _put(
      people,
      meeting.copyWith(
        start: proposal.start,
        end: proposal.end,
        people: {...meeting.people, proposal.by: MeetingResponse.accepted},
        proposal: () => null,
      ),
    );
  }

  @override
  Future<Meeting> cancel(CalendarPeople people, Meeting meeting) async =>
      _put(people, meeting.copyWith(cancelled: true));
}
