import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../home/data/live_space_projection.dart';
import '../domain/event_programme_item.dart';
import 'event_repository.dart';

class LiveEventRepository implements EventRepository {
  const LiveEventRepository(this._network, this._workspace);

  final NetworkCallsRepository _network;
  final AccountWorkspace? _workspace;

  (AccountWorkspace, String) _active(String id) {
    final workspace = _workspace;
    if (workspace == null ||
        workspace.id != id ||
        workspace.kind != 'specials' ||
        workspace.subtype != 'event' ||
        workspace.approval != 'approved') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return (workspace, Uri.encodeComponent(id));
  }

  EventSnapshot _project(
    AccountWorkspace workspace,
    Object? event,
    Object? guests,
  ) {
    final items = guests is DashboardJson ? guests['items'] : guests;
    if (event is! DashboardJson || items is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    final data = LiveHomeData(workspace, {
      'event': event,
      'guests': items,
    }, const {});
    return (workspace: projectLiveWorkspace(data), event: event);
  }

  Future<Object?> _guests(String id) async =>
      accountPayload(await _network.get<Object?>('/event/list-guests/$id/'));

  @override
  Future<EventSnapshot> load(String workspaceId) async {
    final (workspace, id) = _active(workspaceId);
    final (event, guests) = await (
      _network.get<Object?>('/event/get-event/$id/'),
      _network.get<Object?>('/event/list-guests/$id/'),
    ).wait;
    return _project(workspace, accountPayload(event), accountPayload(guests));
  }

  @override
  Future<EventSnapshot> updateEvent(
    String workspaceId,
    Map<String, Object?> fields,
  ) async {
    final (workspace, id) = _active(workspaceId);
    final event = accountPayload(
      await _network.put<Object?>('/event/update-event/$id/', data: fields),
    );
    return _project(workspace, event, await _guests(id));
  }

  /// Runs a guest write, then reloads the event and guests.
  Future<EventSnapshot> _guestWrite(
    String workspaceId,
    String path,
    Map<String, Object?> data,
  ) async {
    final (_, id) = _active(workspaceId);
    accountPayload(await _network.post<Object?>('$path$id/', data: data));
    return load(workspaceId);
  }

  @override
  Future<EventSnapshot> importGuests(
    String workspaceId,
    String text, {
    String? group,
  }) => _guestWrite(workspaceId, '/event/import-guests/', {
    'text': text,
    'group': ?group,
  });

  @override
  Future<EventSnapshot> saveGuest(
    String workspaceId,
    Map<String, Object?> guest,
  ) => _guestWrite(workspaceId, '/event/save-guest/', guest);

  @override
  Future<EventSnapshot> guestAction(
    String workspaceId,
    String action,
    List<String> guestIds, [
    Map<String, Object?> extra = const {},
  ]) => _guestWrite(workspaceId, '/event/guest-action/', {
    'action': action,
    'guest_ids': guestIds,
    ...extra,
  });

  @override
  Future<EventVendorSnapshot> loadVendors(String workspaceId) async {
    final (workspace, id) = _active(workspaceId);
    final (eventResponse, vendorResponse) = await (
      _network.get<Object?>('/event/get-event/$id/'),
      _network.get<Object?>('/event/list-vendors/$id/'),
    ).wait;
    requireAuthorizedResponses([eventResponse, vendorResponse]);
    final event = accountPayload(eventResponse);
    final body = accountPayload(vendorResponse);
    final vendors = body is DashboardJson ? body['items'] : body;
    if (event is! DashboardJson || vendors is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (
      workspace: projectLiveWorkspace(
        LiveHomeData(workspace, {'event': event, 'vendors': vendors}, const {}),
      ),
      payments: {
        for (final row in dashboardRows(vendors))
          if (row['id'] case final String key)
            key: dashboardRows(row['payments']),
      },
    );
  }

  @override
  Future<EventVendorSnapshot> saveVendor(
    String workspaceId,
    Map<String, Object?> fields,
  ) => _vendorWrite(workspaceId, 'save-vendor', fields);

  @override
  Future<EventVendorSnapshot> vendorAction(
    String workspaceId,
    String id,
    String action, [
    Map<String, Object?> extra = const {},
  ]) => _vendorWrite(workspaceId, 'vendor-action', {
    'action': action,
    'vendor_id': id,
    ...extra,
  });

  Future<EventVendorSnapshot> _vendorWrite(
    String workspaceId,
    String path,
    Map<String, Object?> payload,
  ) async {
    final (_, id) = _active(workspaceId);
    final response = await _network.post<Object?>(
      '/event/$path/$id/',
      data: payload,
    );
    if (!response.isSuccess) accountPayload(response);
    return loadVendors(workspaceId);
  }

  @override
  Future<List<EventProgrammeItem>> loadProgramme(String workspaceId) async {
    final (_, id) = _active(workspaceId);
    final body = accountPayload(
      await _network.get<Object?>('/event/list-programme/$id/'),
    );
    final rows = body is DashboardJson ? body['items'] : body;
    if (rows is! List || rows.any((row) => row is! DashboardJson)) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return List.unmodifiable(rows.cast<DashboardJson>().map(_programmeItem));
  }

  EventProgrammeItem _programmeItem(DashboardJson row) {
    final id = dashboardText(row['id']);
    final title = dashboardText(row['title']);
    final segment = EventProgrammeSegment.values
        .where((segment) => segment.name == row['segment'])
        .firstOrNull;
    final status = EventProgrammeStatus.values
        .where((status) => status.name == row['status'])
        .firstOrNull;
    final start = dashboardText(row['start']);
    final duration = dashboardCount(row['duration_min']);
    if (id.isEmpty ||
        title.isEmpty ||
        segment == null ||
        status == null ||
        duration == null ||
        duration < 0 ||
        (start.isNotEmpty && eventProgrammeTime(start) == null)) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (
      id: id,
      title: title,
      segment: segment,
      start: start.isEmpty ? null : start,
      duration: duration,
      location: dashboardText(row['location']),
      owner: dashboardText(row['owner']),
      notes: dashboardText(row['notes']),
      vendorId: row['vendor_id'] is String ? row['vendor_id'] as String : null,
      public: row['public'] == true,
      status: status,
    );
  }

  @override
  Future<List<EventProgrammeItem>> saveProgrammeItem(
    String workspaceId,
    Map<String, Object?> fields,
  ) => _programmeWrite(workspaceId, 'save-programme-item', fields);

  @override
  Future<List<EventProgrammeItem>> programmeAction(
    String workspaceId,
    Map<String, Object?> fields,
  ) => _programmeWrite(workspaceId, 'programme-action', fields);

  Future<List<EventProgrammeItem>> _programmeWrite(
    String workspaceId,
    String endpoint,
    Map<String, Object?> fields,
  ) async {
    final (_, id) = _active(workspaceId);
    final response = await _network.post<Object?>(
      '/event/$endpoint/$id/',
      data: fields,
    );
    if (!response.isSuccess) accountPayload(response);
    return loadProgramme(workspaceId);
  }
}
