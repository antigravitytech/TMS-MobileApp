import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../domain/calendar_item.dart';
import 'meetings_repository.dart';

typedef Json = Map<String, dynamic>;

class LiveMeetingsRepository implements MeetingsRepository {
  const LiveMeetingsRepository(this.network);
  final NetworkCallsRepository network;
  @override
  bool get supported => true;

  @override
  Future<List<Meeting>> list(CalendarPeople people) async {
    final rows = accountPayload(
      await network.get<List<dynamic>>(
        '/calendar/list-meetings/${Uri.encodeComponent(people.scope)}/',
      ),
    );
    return parseCalendar(() => rows.cast<Json>().map(readMeeting).toList());
  }

  Future<Meeting> _post(String action, String id, Json data) async {
    final row = accountPayload(
      await network.post<Json>(
        '/calendar/$action/${Uri.encodeComponent(id)}/',
        data: data,
      ),
    );
    return parseCalendar(() => readMeeting(row));
  }

  @override
  Future<Meeting> book(
    CalendarPeople people,
    MeetingDraft draft, {
    String? conversationId,
  }) => _post('create-meeting', people.scope, {
    'title': draft.title,
    'conversation_id': ?conversationId,
    'attendee_ids': [
      for (final label in draft.people)
        people.ids[label] ??
            (throw const AccountFailure(NetworkFailureType.validation)),
    ],
    ..._range(draft.start, draft.end),
    'location': draft.location,
    'link': draft.link,
    'note': draft.note,
  });

  @override
  Future<Meeting> respond(
    CalendarPeople people,
    Meeting meeting,
    MeetingResponse response,
  ) => _post('respond-meeting', meeting.id, {
    'action': response == MeetingResponse.accepted ? 'accept' : 'decline',
  });

  @override
  Future<Meeting> suggest(
    CalendarPeople people,
    Meeting meeting, {
    required DateTime start,
    required DateTime end,
    required String note,
  }) => _post('respond-meeting', meeting.id, {
    'action': 'propose',
    ..._range(start, end),
    'note': note,
  });

  @override
  Future<Meeting> resolveProposal(
    CalendarPeople people,
    Meeting meeting, {
    required bool accept,
  }) => _post('resolve-proposal', meeting.id, {'accept': accept});

  @override
  Future<Meeting> cancel(CalendarPeople people, Meeting meeting) =>
      _post('cancel-meeting', meeting.id, {});

  static Json _range(DateTime start, DateTime end) => {
    'start_at': start.toUtc().toIso8601String(),
    'end_at': end.toUtc().toIso8601String(),
  };
}

T parseCalendar<T>(T Function() parse) {
  try {
    return parse();
  } on Object {
    throw const AccountFailure(NetworkFailureType.invalidResponse);
  }
}

Meeting readMeeting(Json row) {
  String name(Json person) {
    final full = [
      person['first_name'],
      person['last_name'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    return full.isEmpty ? person['email'] as String : full;
  }

  DateTime at(Json data, String key) =>
      DateTime.parse(data[key] as String).toLocal();
  final status = MeetingStatus.values.byName(row['status'] as String);
  final proposal = row['proposal'] as Json?;
  final attendees = (row['attendees'] as List).cast<Json>();
  final people = <String, MeetingResponse>{};
  final photos = <String, String>{};
  for (final attendee in attendees) {
    final person = attendee['user'] as Json;
    final label = name(person);
    final key = people.containsKey(label)
        ? '$label (${person['email']})'
        : label;
    people[key] = MeetingResponse.values.byName(attendee['response'] as String);
    if (person['photo'] case final String photo) photos[key] = photo;
  }
  return Meeting(
    id: row['id'] as String,
    title: row['title'] as String,
    start: at(row, 'start_at'),
    end: at(row, 'end_at'),
    organizer: name(row['organizer'] as Json),
    organizerPhoto: (row['organizer'] as Json)['photo'] as String?,
    people: people,
    photos: photos,
    note: row['note'] as String? ?? '',
    location: row['location'] as String? ?? '',
    link: row['link'] as String? ?? '',
    cancelled: status == MeetingStatus.cancelled,
    conversationId: row['conversation_id'] as String?,
    serverStatus: status,
    canRespond: row['can_respond'] == true,
    canCancel: row['can_cancel'] == true,
    canResolve: row['can_resolve_proposal'] == true,
    isOrganizer: row['is_organizer'] == true,
    myResponse: row['my_response'] == null
        ? null
        : MeetingResponse.values.byName(row['my_response'] as String),
    proposal: proposal == null
        ? null
        : (
            by: name(proposal['by'] as Json),
            start: at(proposal, 'start_at'),
            end: at(proposal, 'end_at'),
            note: proposal['note'] as String? ?? '',
          ),
  );
}
