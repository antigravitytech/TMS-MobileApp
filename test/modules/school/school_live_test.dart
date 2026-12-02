import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/school/application/school_controller.dart';
import 'package:sabi_pipu_tms/modules/school/data/school_items.dart';

void main() {
  late _Transport transport;
  late ProviderContainer c;

  setUp(() {
    transport = _Transport();
    c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'fam',
            'name': 'The Adeyemis',
            'kind': 'family',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
  });

  Future<SchoolController> load() async {
    final sub = c.listen(schoolControllerProvider('fam'), (_, _) {});
    addTearDown(sub.close);
    final school = c.read(schoolControllerProvider('fam'));
    await school.ready;
    return school;
  }

  SchoolItem item(SchoolController s, String id) =>
      s.items.firstWhere((i) => i.id == id);

  test('the diary lists items, children and work to check', () async {
    final school = await load();
    expect(transport.reads, {
      '/school/list-items/fam/',
      '/workspace/list-members/fam/',
    });
    expect(school.children.map((c) => c.name), ['Tobi Adeyemi']);
    expect(school.head, 'Mama Bisi');
    final maths = item(school, 'i1');
    expect(
      (maths.type, maths.subject, maths.child),
      ('hw', 'Maths', 'Tobi Adeyemi'),
    );
    expect(maths.group, 'od');
    expect(maths.keyed, isFalse);
    final redo = item(school, 'i3');
    expect((redo.check, redo.note), (SchoolCheck.redo, 'Show your working'));
    expect(item(school, 'i4').type, 'buy');
    // Done but not checked, and I can check it.
    expect(school.checks.map((i) => i.id), ['i2']);
  });

  test('done and reopen use item actions; checks follow', () async {
    final school = await load();
    expect(await school.toggle(item(school, 'i1')), isTrue);
    expect(transport.writes.last.$1, '/school/item-action/fam/');
    expect(transport.writes.last.$2, {
      'id': 'i1',
      'action': 'done',
      'note': null,
    });
    expect(school.checks.map((i) => i.id), ['i2', 'i1']);
    expect(await school.toggle(item(school, 'i1')), isTrue);
    expect((transport.writes.last.$2 as Map)['action'], 'reopen');
    expect(school.checks.map((i) => i.id), ['i2']);
  });

  test('looks good checks; do it again sends the note back', () async {
    final school = await load();
    final work = school.checks.single;
    expect(
      await school.reviewItem(work, approve: false, note: ' Neater '),
      isTrue,
    );
    expect(transport.writes.last.$2, {
      'id': 'i2',
      'action': 'redo',
      'note': 'Neater',
    });
    expect(school.checks, isEmpty);
    final returned = item(school, 'i2');
    expect(
      (returned.check, returned.note, returned.done),
      (SchoolCheck.redo, 'Neater', false),
    );
  });

  test('adding sends the kind, title and chosen child', () async {
    final school = await load();
    school.select('Tobi Adeyemi');
    expect(await school.add('buy', ' Cardboard '), isTrue);
    expect(transport.writes.last.$2, {
      'id': null,
      'kind': 'supplies',
      'title': 'Cardboard',
      'child_id': 'u-tobi',
    });
    expect(school.items.first.title, 'Cardboard');
    expect(await school.add('hw', '  '), isFalse);
  });

  test('items I can\'t mark done send nothing', () async {
    final school = await load();
    expect(await school.toggle(item(school, 'i4')), isFalse);
    expect(transport.writes, isEmpty);
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>{};
  final writes = <(String, Object?)>[];
  final status = <String, String>{'i1': 'todo', 'i2': 'done', 'i3': 'redo'};
  final feedback = <String, String?>{'i3': 'Show your working'};

  Map<String, dynamic> _item(String id) => <String, dynamic>{
    ...<String, Map<String, dynamic>>{
      'i1': {
        'id': 'i1',
        'kind': 'assignment',
        'title': 'Maths homework',
        'child': {'id': 'u-tobi', 'first_name': 'Tobi', 'last_name': 'Adeyemi'},
        'subject': 'Maths',
        'due': '2020-01-01',
        'can_mark_done': true,
        'can_check': true,
      },
      'i2': {
        'id': 'i2',
        'kind': 'assignment',
        'title': 'Spelling',
        'child': 'u-tobi',
        'can_mark_done': true,
        'can_check': true,
      },
      'i3': {
        'id': 'i3',
        'kind': 'test',
        'title': 'Fractions',
        'note': 'Chapter 4',
        'can_mark_done': true,
        'can_check': true,
      },
      'i4': {
        'id': 'i4',
        'kind': 'supplies',
        'title': 'Glue',
        'status': 'todo',
        'can_mark_done': false,
        'can_check': false,
      },
    }[id]!,
    'status': status[id] ?? 'todo',
    'feedback': feedback[id],
  };

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    reads.add(path);
    final Object body = path.contains('list-items')
        ? [
            for (final id in ['i1', 'i2', 'i3', 'i4']) _item(id),
          ]
        : {
            'items': [
              {
                'role': 'owner',
                'user': {
                  'id': 'u-mama',
                  'first_name': 'Mama',
                  'last_name': 'Bisi',
                },
              },
              {
                'role': 'member',
                'user': {
                  'id': 'u-tobi',
                  'first_name': 'Tobi',
                  'last_name': 'Adeyemi',
                },
              },
            ],
          };
    return ApiResponse<T>.success(body as T);
  }

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    writes.add((path, data));
    final body = data! as Map;
    if (path.contains('save-item')) {
      return ApiResponse<T>.success(
        <String, dynamic>{
              'id': 'new',
              'kind': body['kind'],
              'title': body['title'],
              'child': body['child_id'],
              'status': 'todo',
              'can_mark_done': true,
              'can_check': true,
            }
            as T,
      );
    }
    final id = body['id'] as String;
    status[id] = switch (body['action']) {
      'done' => 'done',
      'check' => 'checked',
      'redo' => 'redo',
      _ => 'todo',
    };
    if (body['action'] == 'redo') feedback[id] = body['note'] as String?;
    return ApiResponse<T>.success(_item(id) as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
