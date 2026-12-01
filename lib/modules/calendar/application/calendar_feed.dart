import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../data/calendar_reads.dart';
import '../domain/calendar_item.dart';
import 'calendar_people.dart';

final calendarFeedProvider = FutureProvider.autoDispose
    .family<List<CalendarItem>, DateTime>((ref, month) async {
      final ws = ref.watch(activeLiveWorkspaceProvider);
      if (ws == null) return [];
      final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      return guardSession(
        ref,
        () => CalendarReads(
          ref.watch(networkCallsRepositoryProvider),
        ).feed(ws.id, month),
      );
    });
typedef SlotRequest = ({String person, DateTime date, int minutes});
final availabilityProvider = FutureProvider.autoDispose
    .family<Availability, SlotRequest>((ref, request) async {
      final reads = CalendarReads(ref.watch(networkCallsRepositoryProvider));
      final people = await ref.watch(calendarPeopleProvider.future);
      return guardSession(
        ref,
        () => reads.availability(
          people.scope,
          people.ids[request.person]!,
          request.date,
          request.minutes,
        ),
      );
    });

final meetingDetailProvider = FutureProvider.autoDispose
    .family<Meeting, String>((ref, id) {
      ref.watch(activeLiveWorkspaceProvider);
      final reads = CalendarReads(ref.watch(networkCallsRepositoryProvider));
      return guardSession(ref, () => reads.meeting(id));
    }, retry: (_, _) => null);
