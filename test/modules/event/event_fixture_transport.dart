part of 'live_event_test.dart';

class _EventTransport implements NetworkCallsRepository {
  Map<String, dynamic>? lastPut, lastPost;
  bool loseTableResponse = false;
  bool loseVendorPaymentResponse = false;
  final vendorWrites = <Map<String, dynamic>>[];
  final vendors = <Map<String, dynamic>>[];
  final programme = <Map<String, dynamic>>[];
  final programmeWrites = <Map<String, dynamic>>[];
  final event = <String, dynamic>{
    'id': 'ev-1',
    'name': 'Chinwe & Dayo\'s Wedding',
    'hosts': 'The Okafors',
    'date': '2026-12-19',
    'start_time': '14:00',
    'venue': 'Eko Hall',
    'capacity': 300,
    'budget': 8500000,
    'rsvp_deadline': '2026-12-01',
    'tables': [],
    'share_token': 'secret',
    'rsvp_open': true,
    'groups': ['Family', 'Friends'],
    'meal_options': ['Jollof', 'Fried rice'],
  };
  final prep = <Map<String, dynamic>>[
    {
      'id': 'todo-1',
      'title': 'Book the DJ',
      'owner': 'u-ada',
      'status': 'open',
    },
  ];
  final notices = <Map<String, dynamic>>[];
  final spaceWrites = <Map<String, dynamic>>[];
  Map<String, dynamic> get space => {
    'kind': 'specials',
    'subtype': 'event',
    'headline': {'title': 'Fixture wedding', 'date': null, 'members': 2},
    'modules': [
      {'type': 'checklist', 'key': 'prep', 'items': prep},
      {'type': 'notices', 'key': 'notices', 'items': notices},
    ],
  };
  final guests = <Map<String, dynamic>>[
    {
      'id': 'g-1',
      'name': 'Mr & Mrs Okafor',
      'party_size': 2,
      'attending_count': 2,
      'rsvp': 'attending',
    },
    {'id': 'g-2', 'name': 'Chinwe Eke', 'party_size': 1, 'rsvp': 'not_sent'},
    {'id': 'g-3', 'name': 'Tunde', 'party_size': 1, 'rsvp': 'invited'},
  ];

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onReceiveProgress,
  }) async {
    final Object payload = switch (path) {
      '/event/get-event/event/' => event,
      '/event/list-guests/event/' => [
        for (final g in guests) {...g},
      ],
      '/event/list-vendors/event/' => {'items': vendors},
      '/event/list-programme/event/' => {'items': programme},
      '/notification/get-unread-count/event/' => {'unread': 0},
      '/home/get-space/event/' => space,
      '/workspace/list-members/event/' => {
        'items': [
          {
            'user': {'id': 'u-ada', 'first_name': 'Ada', 'last_name': 'Obi'},
            'job_title': 'Planner',
          },
        ],
        'total_pages': 1,
      },
      _ => <String, dynamic>{},
    };
    return ApiResponse.success(payload as T);
  }

  @override
  Future<ApiResponse<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
  }) async {
    expectSync(path, '/event/update-event/event/');
    lastPut = Map<String, dynamic>.from(data as Map);
    event.addAll(lastPut!);
    if (loseTableResponse && lastPut!.containsKey('tables')) {
      loseTableResponse = false;
      return ApiResponse.error(
        'Fixture timeout',
        failureType: NetworkFailureType.timeout,
      );
    }
    return ApiResponse.success(event as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    final request = Map<String, dynamic>.from(data as Map);
    lastPost = request;
    if (path == '/home/space-action/event/') {
      spaceWrites.add(request);
      final rows = request['module'] == 'prep' ? prep : notices;
      switch (request['action']) {
        case 'add':
          final fields = Map<String, dynamic>.from(request['fields'] as Map);
          rows.add({
            'id': '${request['module']}-${spaceWrites.length}',
            if (request['module'] == 'notices') ...{
              'text': fields['title'],
              'at': '2026-12-11T09:00:00Z',
            } else ...{
              ...fields,
              'status': 'open',
            },
          });
        case 'status':
          rows.singleWhere((row) => row['id'] == request['item'])['status'] =
              request['status'];
        case 'remove':
          rows.removeWhere((row) => row['id'] == request['item']);
      }
      return ApiResponse.success(space as T);
    }
    if (path == '/event/save-programme-item/event/') {
      programmeWrites.add(request);
      final id = request['id'];
      if (id == null) {
        programme.add({...request, 'id': 'p-${programmeWrites.length}'});
      } else {
        programme.singleWhere((row) => row['id'] == id).addAll(request);
      }
      return ApiResponse.success(<String, dynamic>{} as T);
    }
    if (path == '/event/programme-action/event/') {
      programmeWrites.add(request);
      final index = programme.indexWhere(
        (row) => row['id'] == request['item_id'],
      );
      switch (request['action']) {
        case 'move':
          programme.insert(
            index + (request['dir'] == 'up' ? -1 : 1),
            programme.removeAt(index),
          );
        case 'delete':
          programme.removeAt(index);
        case 'retime':
          var start = eventProgrammeTime(request['start'] as String)!;
          for (final row in programme) {
            row['start'] = DateFormat.Hm().format(start);
            start = start.add(Duration(minutes: row['duration_min'] as int));
          }
        case 'set_status':
          for (var earlier = 0; earlier < index; earlier++) {
            programme[earlier]['status'] = 'done';
          }
          programme[index]['status'] = request['status'];
      }
      return ApiResponse.success(<String, dynamic>{} as T);
    }
    if (path == '/event/save-vendor/event/') {
      vendorWrites.add(request);
      final id = request['id'];
      if (id == null) {
        vendors.add({
          ...request,
          'id': 'v-${vendors.length + 1}',
          'payments': <Map<String, dynamic>>[],
        });
      } else {
        vendors.singleWhere((row) => row['id'] == id).addAll(request);
      }
      return ApiResponse.success(<String, dynamic>{} as T);
    }
    if (path == '/event/vendor-action/event/') {
      vendorWrites.add(request);
      final vendor = vendors.singleWhere(
        (row) => row['id'] == request['vendor_id'],
      );
      if (request['action'] == 'delete') {
        vendors.remove(vendor);
      } else if (request['action'] == 'pay') {
        (vendor['payments'] as List).add({
          'amount': request['amount'],
          'note': request['note'],
        });
        if (loseVendorPaymentResponse) {
          loseVendorPaymentResponse = false;
          return ApiResponse.error(
            'Fixture timeout',
            failureType: NetworkFailureType.timeout,
          );
        }
      }
      return ApiResponse.success(<String, dynamic>{} as T);
    }
    if (path == '/event/save-guest/event/') {
      final id = request['id'];
      if (id == null) {
        guests.add({
          ...request,
          'id': 'g-${guests.length + 1}',
          'rsvp': 'not_sent',
        });
      } else {
        guests.singleWhere((g) => g['id'] == id).addAll(request);
      }
      return ApiResponse.success(<String, dynamic>{} as T);
    }
    if (path == '/event/import-guests/event/') {
      for (final line in (request['text'] as String).split('\n')) {
        final parts = line.split(',').map((s) => s.trim()).toList();
        guests.add({
          'id': 'g-${guests.length + 1}',
          'name': parts.first,
          'party_size': parts.length == 3 ? int.parse(parts[2]) : 1,
          'rsvp': 'not_sent',
          'group': ?request['group'],
        });
      }
      return ApiResponse.success(<Object>[] as T);
    }
    expectSync(path, '/event/guest-action/event/');
    final ids = (request['guest_ids'] as List).cast<String>();
    for (final guest in guests.where((g) => ids.contains(g['id']))) {
      switch (request['action']) {
        case 'invite':
          guest['rsvp'] = 'invited';
        case 'set_rsvp':
          guest['rsvp'] = request['rsvp'];
        case 'set_table':
          guest['table_id'] = request['table_id'];
        case 'check_in':
          guest['checked_in_at'] = request['undo'] == true
              ? null
              : '2026-12-19T14:00:00Z';
      }
    }
    if (request['action'] == 'delete') {
      guests.removeWhere((g) => ids.contains(g['id']));
    }
    return ApiResponse.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
