import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/network_calls_repository.dart';
import '../domain/calendar_item.dart';
import 'live_meetings_repository.dart';
import 'mock_meetings_repository.dart';

/// Who the calendar is for: my name, the people I can book, and the
/// workspace the meetings belong to.
typedef CalendarPeople = ({
  String scope,
  String me,
  List<String> people,
  Map<String, String> ids,

  /// Profile photos by the names in [people], for those who have one.
  Map<String, String> photos,
});

final meetingsRepositoryProvider = Provider<MeetingsRepository>(
  (ref) => ref.watch(environmentProvider).isLive
      ? LiveMeetingsRepository(ref.watch(networkCallsRepositoryProvider))
      : MockMeetingsRepository(),
);

/// Meetings booked between people in a workspace.
abstract class MeetingsRepository {
  /// False when the backend has no meetings yet; the calendar then hides
  /// booking and meeting requests.
  bool get supported;

  Future<List<Meeting>> list(CalendarPeople people);
  Future<Meeting> book(
    CalendarPeople people,
    MeetingDraft draft, {
    String? conversationId,
  });

  /// Answers a meeting I was invited to.
  Future<Meeting> respond(
    CalendarPeople people,
    Meeting meeting,
    MeetingResponse response,
  );

  /// Suggests another time for a meeting I was invited to.
  Future<Meeting> suggest(
    CalendarPeople people,
    Meeting meeting, {
    required DateTime start,
    required DateTime end,
    required String note,
  });

  /// The organiser takes the suggested time or keeps the original.
  Future<Meeting> resolveProposal(
    CalendarPeople people,
    Meeting meeting, {
    required bool accept,
  });

  Future<Meeting> cancel(CalendarPeople people, Meeting meeting);
}
