import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/admin/domain/admin.dart' show RoutineKind;
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/calendar/data/calendar_reads.dart';
import 'package:sabi_pipu_tms/modules/calendar/data/live_meetings_repository.dart';
import 'package:sabi_pipu_tms/modules/calendar/domain/calendar_item.dart';
import 'package:sabi_pipu_tms/modules/visitors/data/public_pass_repository.dart';

class _Fixture implements NetworkCallsRepository {
  Object? reply;
  late Invocation last;
  @override
  dynamic noSuchMethod(Invocation call) {
    last = call;
    if (call.memberName == #get && reply is List) {
      return Future.value(ApiResponse<List<dynamic>>.success(reply as List));
    }
    if (call.memberName == #post && reply == null) {
      return Future.value(ApiResponse<dynamic>.success(null));
    }
    return Future.value(
      ApiResponse<Map<String, dynamic>>.success(reply as Map<String, dynamic>),
    );
  }
}

void main() {
  final start = DateTime.utc(2026, 12, 2, 12);
  final end = start.add(const Duration(minutes: 30));
  final meeting = {
    'id': 'm',
    'title': 'Planning',
    'start_at': start.toIso8601String(),
    'end_at': end.toIso8601String(),
    'organizer': {'first_name': 'Host', 'last_name': 'One'},
    'attendees': [
      {
        'user': {'first_name': 'Guest', 'last_name': 'Two'},
        'response': 'pending',
      },
    ],
    'status': 'pending',
    'is_organizer': true,
    'can_cancel': true,
    'can_respond': false,
  };
  test(
    'meeting writes preserve chat, attendee IDs, UTC range and server permissions',
    () async {
      final network = _Fixture()..reply = meeting;
      final repo = LiveMeetingsRepository(network);
      const people = (
        scope: 'ws',
        me: 'Host One',
        people: ['Guest Two'],
        ids: {'Guest Two': 'guest'},
        photos: <String, String>{},
      );
      final m = await repo.book(people, (
        title: 'Planning',
        start: start,
        end: end,
        people: people.people,
        link: '',
        location: '',
        note: '',
      ), conversationId: 'chat');
      expect(
        network.last.positionalArguments.single,
        '/calendar/create-meeting/ws/',
      );
      expect(
        network.last.namedArguments[#data],
        containsPair('conversation_id', 'chat'),
      );
      expect(
        network.last.namedArguments[#data],
        containsPair('attendee_ids', ['guest']),
      );
      expect(m.canCancel, true);
      expect(m.canRespond, false);
      await repo.respond(people, m, MeetingResponse.accepted);
      expect(network.last.namedArguments[#data], {'action': 'accept'});
      await repo.suggest(people, m, start: start, end: end, note: 'later');
      expect(
        network.last.namedArguments[#data],
        containsPair('action', 'propose'),
      );
      await repo.resolveProposal(people, m, accept: false);
      expect(
        network.last.positionalArguments.single,
        '/calendar/resolve-proposal/m/',
      );
      await repo.cancel(people, m);
      expect(
        network.last.positionalArguments.single,
        '/calendar/cancel-meeting/m/',
      );
    },
  );
  test(
    'feed preserves workspace date, project reference and done status',
    () async {
      final network = _Fixture()
        ..reply = [
          {
            'id': 'project:p',
            'kind': 'project',
            'title': 'Deadline',
            'date': '2026-12-02',
            'start_at': '2026-12-01T23:30:00Z',
            'ref_id': 'p',
            'done': true,
          },
        ];
      final rows = await CalendarReads(network).feed('ws', DateTime(2026, 12));
      expect(network.last.namedArguments[#queryParameters], {
        'date_from': '2026-11-30',
        'date_to': '2027-01-10',
      });
      expect(rows.single.on(DateTime(2026, 12, 2)), true);
      expect(rows.single.recordId, 'p');
      expect(rows.single.done, true);
    },
  );
  test(
    'feed reads a routine kind from status and a milestone project',
    () async {
      final network = _Fixture()
        ..reply = [
          for (final (id, kind, status, ref) in [
            ('routine:r:2026-12-02', 'routine', 'task', 'r'),
            ('routine:s:2026-12-02', 'routine', 'report', 's'),
            ('milestone:m', 'milestone', null, 'project-1'),
          ])
            {
              'id': id,
              'kind': kind,
              'title': kind,
              'subtitle': 'Checkout v2',
              'date': '2026-12-02',
              'status': status,
              'ref_id': ref,
              'done': false,
            },
        ];
      final rows = await CalendarReads(network).feed('ws', DateTime(2026, 12));
      expect(rows[0].routine, RoutineKind.task);
      expect(rows[1].routine, RoutineKind.report);
      expect(rows[2].routine, isNull);
      expect(rows[2].recordId, 'project-1');
      expect(rows[2].detail, 'Checkout v2');
    },
  );
  test('availability uses requested member, date and duration', () async {
    final network = _Fixture()..reply = {'work_start': null, 'slots': []};
    final result = await CalendarReads(
      network,
    ).availability('ws', 'guest', DateTime(2026, 12, 2), 45);
    expect(
      network.last.positionalArguments.single,
      '/calendar/get-availability/ws/guest/',
    );
    expect(network.last.namedArguments[#queryParameters], {
      'date': '2026-12-02',
      'duration': 45,
    });
    expect(result.offDay, true);
    expect(result.slots, isEmpty);
  });
  test('public pass reads and actions both omit authentication', () async {
    final network = _Fixture()
      ..reply = {
        'code': 'GEN-X',
        'guest_name': 'Guest',
        'organization': 'Office',
        'desk': 'Main',
        'status': 'admitted',
        'valid_on': '2026-12-02',
        'directions': 'Reception',
      };
    final repo = PublicPassRepository(network);
    expect((await repo.load('GEN-X')).directions, 'Reception');
    expect(network.last.namedArguments[#withToken], false);
    network.reply = null;
    await repo.act('GEN-X', 'leave');
    expect(
      network.last.positionalArguments.single,
      '/visitor/public-pass-action/GEN-X/',
    );
    expect(network.last.namedArguments[#withToken], false);
  });
}
