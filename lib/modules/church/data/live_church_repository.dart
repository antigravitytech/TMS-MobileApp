import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../domain/church_care.dart';
import '../domain/church_giving.dart';
import '../domain/church_service.dart';
import 'church_repository.dart';

class LiveChurchRepository implements ChurchRepository {
  const LiveChurchRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  String _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'church' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(id);
  }

  static ChurchSnapshot _parse(Object? body) {
    if (body is! DashboardJson || body['services'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    final services = [
      for (final row in dashboardRows(body['services']))
        ?ChurchService.parse(row),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return (
      services: services,
      funds: [
        for (final row in dashboardRows(body['funds'])) ?ChurchFund.parse(row),
      ],
      gifts: [
        for (final row in dashboardRows(body['giving'])) ?parseChurchGift(row),
      ]..sort((a, b) => b.date.compareTo(a.date)),
      pledges: [
        for (final row in dashboardRows(body['pledges']))
          ?ChurchPledge.parse(row),
      ],
      units: [
        for (final row in dashboardRows(body['units'])) ?ChurchUnit.parse(row),
      ],
      prayers: [
        for (final row in dashboardRows(body['prayers']))
          ?churchPrayerRecord(row),
      ],
      firstTimers: dashboardRows(body['first_timers']),
      canManage: body['can_manage'] == true,
    );
  }

  @override
  Future<ChurchSnapshot> load(String workspaceId) async {
    final id = _active(workspaceId);
    return _parse(
      accountPayload(await _network.get<Object?>('/church/get-church/$id/')),
    );
  }

  Future<ChurchSnapshot> _action(
    String workspaceId,
    Map<String, Object?> data,
  ) async {
    final id = _active(workspaceId);
    return _parse(
      accountPayload(
        await _network.post<Object?>('/church/action/$id/', data: data),
      ),
    );
  }

  @override
  Future<ChurchSnapshot> saveService(String workspaceId, ServiceDraft draft) =>
      _action(workspaceId, {
        'action': 'save_service',
        'service': {
          'id': ?draft.id,
          'title': draft.title,
          'date': DateFormat('yyyy-MM-dd').format(draft.date),
          'time': ?draft.time,
          if (draft.venue.isNotEmpty) 'venue': draft.venue,
          if (draft.minister.isNotEmpty) 'minister': draft.minister,
          if (draft.theme.isNotEmpty) 'theme': draft.theme,
          if (draft.scripture.isNotEmpty) 'scripture': draft.scripture,
        },
      });

  @override
  Future<ChurchSnapshot> deleteService(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'delete_service', 'id': id});

  @override
  Future<ChurchSnapshot> setRoster(
    String workspaceId,
    String id,
    List<RosterSlot> roster,
  ) => _action(workspaceId, {
    'action': 'set_roster',
    'id': id,
    'roster': [
      for (final slot in roster)
        {
          'role': slot.role,
          if (slot.personId case final person?)
            'person_id': person
          else
            'name': slot.name,
        },
    ],
  });

  @override
  Future<ChurchSnapshot> recordAttendance(
    String workspaceId,
    String id,
    ServiceAttendance attendance,
  ) => _action(workspaceId, {
    'action': 'record_attendance',
    'id': id,
    'attendance': {
      'men': attendance.men,
      'women': attendance.women,
      'children': attendance.children,
      'online': attendance.online,
      'first_timers': attendance.firstTimers,
    },
  });

  @override
  Future<ChurchSnapshot> act(
    String workspaceId,
    Map<String, Object?> payload,
  ) => _action(workspaceId, payload);

  static String _day(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

  @override
  Future<ChurchSnapshot> recordGiving(
    String workspaceId, {
    required String fundId,
    required int kobo,
    required String method,
    required DateTime date,
    String name = '',
    String? memberId,
    String note = '',
  }) => _action(workspaceId, {
    'action': 'record_giving',
    'giving': {
      'fund_id': fundId,
      'amount': churchAmount(kobo),
      'method': method,
      'date': _day(date),
      'member_id': ?memberId,
      if (name.isNotEmpty) 'name': name,
      if (note.isNotEmpty) 'note': note,
    },
  });

  @override
  Future<ChurchSnapshot> deleteGiving(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'delete_giving', 'id': id});

  @override
  Future<ChurchSnapshot> saveFund(String workspaceId, FundDraft draft) =>
      _action(workspaceId, {
        'action': 'save_fund',
        'id': ?draft.id,
        'name': draft.name,
        'kind': draft.kind,
        if (draft.target > 0) 'target': churchAmount(draft.target),
        if (draft.description.isNotEmpty) 'description': draft.description,
        if (draft.deadline case final deadline?) 'deadline': _day(deadline),
      });

  @override
  Future<ChurchSnapshot> deleteFund(String workspaceId, String id) =>
      _action(workspaceId, {'action': 'delete_fund', 'id': id});

  @override
  Future<ChurchSnapshot> addPledge(
    String workspaceId, {
    required String fundId,
    required List<String> memberIds,
    required String name,
    required int kobo,
    DateTime? due,
  }) => _action(workspaceId, {
    'action': 'add_pledge',
    'fund_id': fundId,
    'member_ids': memberIds,
    if (name.isNotEmpty) 'name': name,
    'amount': churchAmount(kobo),
    if (due != null) 'due': _day(due),
  });

  @override
  Future<ChurchSnapshot> payPledge(String workspaceId, String id, int kobo) =>
      _action(workspaceId, {
        'action': 'pay_pledge',
        'id': id,
        'amount': churchAmount(kobo),
      });

  @override
  Future<List<({String id, String name})>> members(String workspaceId) async {
    final id = _active(workspaceId);
    final members = <({String id, String name})>[];
    for (var page = 1; ; page++) {
      final body = accountPayload(
        await _network.get<Object?>(
          '/workspace/list-members/$id/',
          queryParameters: {'status': 'active', 'page': page, 'page_size': 100},
        ),
      );
      if (body is! DashboardJson || body['items'] is! List) {
        throw const AccountFailure(NetworkFailureType.invalidResponse);
      }
      for (final row in dashboardRows(body['items'])) {
        final user = dashboardObject(row['user']);
        final userId = dashboardText(user['id']);
        if (userId.isEmpty) continue;
        final name = [
          dashboardText(user['first_name']),
          dashboardText(user['last_name']),
        ].where((part) => part.isNotEmpty).join(' ');
        members.add((
          id: userId,
          name: name.isEmpty ? dashboardText(user['email'], userId) : name,
        ));
      }
      if (page >= dashboardInteger(body['total_pages'] ?? page)) {
        return members;
      }
    }
  }
}
