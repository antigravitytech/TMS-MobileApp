import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/projects/data/live_project_detail_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_plan.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_reviews.dart';

Deliverable _d(
  String id, {
  String owner = 'ada',
  String reviewer = 'me',
  DeliverableState state = DeliverableState.submitted,
  DateTime? at,
}) => Deliverable(
  id: id,
  name: 'D $id',
  owner: owner,
  reviewer: reviewer,
  state: state,
  submittedAt: at,
);

ProjectDetail _plan(List<Deliverable> deliverables, {bool closed = false}) =>
    ProjectDetail(
      id: 'p1',
      name: 'Launch',
      health: ProjectHealth.onTrack,
      me: 'me',
      people: const {'ada': 'Ada Obi', 'me': 'Me'},
      acceptOwner: 'boss',
      closed: closed,
      deliverables: deliverables,
    );

void main() {
  test('lists submitted work whose confirmer is me, newest first', () {
    final reviews = newestReviews(
      reviewsWaiting(
        _plan([
          _d('old', at: DateTime(2026, 12, 1)),
          _d('new', at: DateTime(2026, 12, 5)),
          _d('draft', state: DeliverableState.inProgress),
          _d('someone else', reviewer: 'bayo'),
          _d('mine', owner: 'me'),
        ]),
      ),
    );
    expect(reviews.map((r) => r.deliverableId), ['new', 'old']);
    expect(reviews.first.from, 'Ada Obi');
    expect(reviews.first.project, 'Launch');
  });

  test('falls back to the project confirmer, never the owner', () {
    final p = _plan([_d('self', owner: 'ada', reviewer: 'ada')]);
    expect(confirmerOf(p, p.deliverables.single), 'boss');
    expect(reviewsWaiting(p), isEmpty);
  });

  test('drafts and closed projects wait on nobody', () {
    expect(reviewsWaiting(_plan([_d('a')]), draft: true), isEmpty);
    expect(reviewsWaiting(_plan([_d('a')], closed: true)), isEmpty);
  });

  test('live reviews read every plan at once and name the sender', () async {
    final transport = _Transport();
    final reviews = await LiveProjectDetailRepository(
      transport,
      me: 'me',
      workspace: AccountWorkspace.fromJson({
        'id': 'ws',
        'name': 'Acme',
        'kind': 'business',
        'approval_status': 'approved',
      }),
    ).reviews();
    expect(transport.reads, {
      '/project/list-plans/ws/',
      '/project/list-projects/ws/',
      '/workspace/list-members/ws/',
    });
    expect(reviews, hasLength(1));
    final r = reviews.single;
    expect((r.projectId, r.project, r.name), ('p1', 'Launch', 'Copy deck'));
    expect((r.from, r.sentAt), ('Tunde Bakare', DateTime(2026, 12, 4)));
  });
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>{};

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
    Map<String, dynamic> deliverable(String id, String name) => {
      'id': id,
      'name': name,
      'owner': 'ada',
      'reviewer': 'me',
      'state': 'submitted',
      'submitted_by': 'tunde',
      'submitted_at': '2026-12-04',
    };
    final Object body = switch (path) {
      '/project/list-plans/ws/' => [
        {
          'project_id': 'p1',
          'version': 3,
          'deliverables': [deliverable('d1', 'Copy deck')],
        },
        // Unreadable: no version. Skipped without hiding the others.
        {'project_id': 'p1'},
        {
          'project_id': 'p2',
          'version': 1,
          'draft': true,
          'deliverables': [deliverable('d2', 'Draft work')],
        },
      ],
      '/project/list-projects/ws/' => {
        'items': [
          {'id': 'p1', 'name': 'Launch'},
          {'id': 'p2', 'name': 'Rebrand'},
        ],
      },
      '/workspace/list-members/ws/' => {
        'items': [
          {
            'user': {
              'id': 'tunde',
              'first_name': 'Tunde',
              'last_name': 'Bakare',
            },
          },
        ],
      },
      _ => throw StateError('Unexpected $path'),
    };
    return ApiResponse<T>.success(body as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
