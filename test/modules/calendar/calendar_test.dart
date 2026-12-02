import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/calendar/application/calendar_controller.dart';
import 'package:sabi_pipu_tms/modules/calendar/data/live_meetings_repository.dart';
import 'package:sabi_pipu_tms/modules/calendar/data/mock_meetings_repository.dart';
import 'package:sabi_pipu_tms/modules/calendar/domain/calendar_item.dart';

void main() {
  // A Monday, so the seeded meetings land on working days.
  final monday = DateTime(2026, 11, 30, 8);
  const people = (
    scope: 'family',
    me: 'Ibrahim Musa',
    people: ['Funmi Ibrahim', 'Tobi Ibrahim', 'Kwame Mensah', 'Bisi Ola'],
  );

  group('free slots', () {
    final day = DateTime(2026, 12, 2);
    Meeting busy(int hour, int minutes) => Meeting(
      id: 'b$hour',
      title: 'Busy',
      start: DateTime(2026, 12, 2, hour),
      end: DateTime(2026, 12, 2, hour).add(Duration(minutes: minutes)),
      organizer: 'X',
      people: const {},
    );

    test('fill working hours around meetings', () {
      final slots = freeSlots(day, const Duration(minutes: 60), [busy(10, 60)]);
      expect(slots.first, DateTime(2026, 12, 2, 9));
      expect(slots, isNot(contains(DateTime(2026, 12, 2, 9, 30))));
      expect(slots, isNot(contains(DateTime(2026, 12, 2, 10))));
      expect(slots, contains(DateTime(2026, 12, 2, 11)));
      expect(slots.last, DateTime(2026, 12, 2, 16));
    });

    test('ignore cancelled meetings and skip weekends and the past', () {
      final cancelled = Meeting(
        id: 'c',
        title: 'Off',
        start: DateTime(2026, 12, 2, 9),
        end: DateTime(2026, 12, 2, 17),
        organizer: 'X',
        people: const {},
        cancelled: true,
      );
      expect(
        freeSlots(day, const Duration(minutes: 30), [cancelled]),
        hasLength(16),
      );
      expect(
        freeSlots(DateTime(2026, 12, 5), const Duration(minutes: 30), []),
        isEmpty,
      );
      final now = DateTime(2026, 12, 2, 15, 10);
      expect(
        freeSlots(day, const Duration(minutes: 30), [], now: now).first,
        DateTime(2026, 12, 2, 15, 30),
      );
    });
  });

  group('mock meetings', () {
    late MockMeetingsRepository repository;
    setUp(() => repository = MockMeetingsRepository(clock: () => monday));

    test(
      'seed a request waiting for my answer with the workspace people',
      () async {
        final meetings = await repository.list(people);
        final requests = meetings.where(
          (m) =>
              m.organizer != people.me &&
              m.people[people.me] == MeetingResponse.pending,
        );
        expect(requests.single.title, 'Quarter plan review');
        expect(requests.single.organizer, 'Funmi Ibrahim');
        expect(
          meetings.every((m) => m.start.weekday < DateTime.saturday),
          isTrue,
        );
      },
    );

    test('answer, suggest, move and cancel a meeting', () async {
      final request = (await repository.list(
        people,
      )).firstWhere((m) => m.title == 'Quarter plan review');
      final accepted = await repository.respond(
        people,
        request,
        MeetingResponse.accepted,
      );
      expect(accepted.status, MeetingStatus.confirmed);

      final later = request.start.add(const Duration(days: 1));
      final suggested = await repository.suggest(
        people,
        accepted,
        start: later,
        end: later.add(const Duration(hours: 1)),
        note: 'Clash',
      );
      expect(suggested.proposal?.by, people.me);

      final moved = await repository.resolveProposal(
        people,
        suggested,
        accept: true,
      );
      expect(moved.start, later);
      expect(moved.proposal, isNull);

      final cancelled = await repository.cancel(people, moved);
      expect(cancelled.status, MeetingStatus.cancelled);
      expect(
        (await repository.list(
          people,
        )).firstWhere((m) => m.id == request.id).cancelled,
        isTrue,
      );
    });

    test('book a meeting that waits for every guest', () async {
      final start = DateTime(2026, 12, 3, 11);
      final booked = await repository.book(people, (
        people: ['Tobi Ibrahim', 'Bisi Ola'],
        title: 'Menu for Sunday',
        start: start,
        end: start.add(const Duration(minutes: 30)),
        link: '',
        location: 'Kitchen',
        note: '',
      ));
      expect(booked.organizer, people.me);
      expect(booked.status, MeetingStatus.pending);
      expect(
        (await repository.list(people)).map((m) => m.id),
        contains(booked.id),
      );
    });

    test('keep each workspace separate', () async {
      final other = (scope: 'church', me: 'Pastor Ade', people: ['Grace']);
      await repository.cancel(people, (await repository.list(people)).first);
      expect((await repository.list(other)).any((m) => m.cancelled), isFalse);
    });
  });

  test('live meetings are hidden until the backend has them', () async {
    const live = LiveMeetingsRepository();
    expect(live.supported, isFalse);
    expect(await live.list(people), isEmpty);
  });
}
