import '../../../core/network/api_response.dart';
import '../../authentication/domain/account.dart';
import '../domain/calendar_item.dart';
import 'meetings_repository.dart';

/// The backend has no meetings API yet. The calendar still shows tasks,
/// reviews, birthdays and journal reminders in live mode.
class LiveMeetingsRepository implements MeetingsRepository {
  const LiveMeetingsRepository();

  @override
  bool get supported => false;

  @override
  Future<List<Meeting>> list(CalendarPeople people) async => const [];

  Never _unsupported() =>
      throw const AccountFailure(NetworkFailureType.notFound);

  @override
  Future<Meeting> book(CalendarPeople people, MeetingDraft draft) async =>
      _unsupported();

  @override
  Future<Meeting> respond(
    CalendarPeople people,
    Meeting meeting,
    MeetingResponse response,
  ) async => _unsupported();

  @override
  Future<Meeting> suggest(
    CalendarPeople people,
    Meeting meeting, {
    required DateTime start,
    required DateTime end,
    required String note,
  }) async => _unsupported();

  @override
  Future<Meeting> resolveProposal(
    CalendarPeople people,
    Meeting meeting, {
    required bool accept,
  }) async => _unsupported();

  @override
  Future<Meeting> cancel(CalendarPeople people, Meeting meeting) async =>
      _unsupported();
}
