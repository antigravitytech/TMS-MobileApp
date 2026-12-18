import 'package:intl/intl.dart' show DateFormat;

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';
import '../domain/poll.dart';
import 'polls_repository.dart';

/// Polls over `/poll/`: list, create (optionally into a chat), vote, close
/// and delete.
class LivePollsRepository implements PollsRepository {
  const LivePollsRepository(this._network, {this.me});

  final NetworkCallsRepository _network;
  final String? me;

  static final _day = DateFormat('yyyy-MM-dd');
  static String _id(String value) => Uri.encodeComponent(value);

  @override
  Future<List<Poll>> list(String workspaceId) async {
    final body = accountPayload(
      await _network.get<Object?>(
        '/poll/list-polls/${_id(workspaceId)}/',
        queryParameters: {'page_size': 50},
      ),
    );
    if (body is! DashboardJson || body['items'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return [
      for (final row in dashboardRows(body['items'])) ?parsePoll(row, me: me),
    ];
  }

  @override
  Future<Poll> create(String workspaceId, PollDraft draft) async => _one(
    await _network.post<Object?>(
      '/poll/create-poll/${_id(workspaceId)}/',
      data: {
        'question': draft.question,
        'options': draft.options,
        'multiple': draft.multiple,
        'conversation_id': draft.conversationId,
        'closes_on': switch (draft.closesOn) {
          final day? => _day.format(day),
          null => null,
        },
      },
    ),
  );

  @override
  Future<Poll> vote(String pollId, Set<String> optionIds) async => _one(
    await _network.post<Object?>(
      '/poll/vote-poll/${_id(pollId)}/',
      data: {'option_ids': optionIds.toList()},
    ),
  );

  @override
  Future<Poll> close(String pollId) async =>
      _one(await _network.post<Object?>('/poll/close-poll/${_id(pollId)}/'));

  @override
  Future<void> delete(String pollId) async {
    final response = await _network.delete<Object?>(
      '/poll/delete-poll/${_id(pollId)}/',
    );
    // A soft delete may answer 204 with no body.
    if (!response.isSuccess) accountPayload(response);
  }

  Poll _one(ApiResponse<Object?> response) {
    final body = accountPayload(response);
    return (body is DashboardJson ? parsePoll(body, me: me) : null) ??
        (throw const AccountFailure(NetworkFailureType.invalidResponse));
  }
}

/// One poll from the API, or null when it lacks an id, question or two
/// options.
Poll? parsePoll(DashboardJson json, {String? me}) {
  final id = dashboardText(json['id']);
  final question = dashboardText(json['question']);
  final options = <PollOption>[
    for (final option in dashboardRows(json['options']))
      if (dashboardText(option['id']) case final optionId
          when optionId.isNotEmpty)
        (
          id: optionId,
          label: dashboardText(option['label']),
          votes: option['votes'] is num
              ? dashboardInteger(option['votes'])
              : null,
        ),
  ];
  if (id.isEmpty || question.isEmpty || options.length < 2) return null;
  final author = dashboardObject(json['created_by']);
  final chat = dashboardObject(json['conversation']);
  return Poll(
    id: id,
    question: question,
    options: options,
    multiple: json['multiple'] == true,
    closed: json['closed'] == true,
    myVotes: {
      for (final vote in json['my_votes'] as List? ?? const [])
        if (vote is String) vote,
    },
    voters: dashboardInteger(json['voters']),
    audience: dashboardInteger(json['audience']),
    owner:
        json['is_owner'] == true ||
        (me != null && dashboardText(author['id']) == me),
    author: _name(author),
    chat: dashboardText(chat['title'], dashboardText(chat['name'])),
    closesOn: dashboardDate(json['closes_on']),
    createdAt: dashboardDate(json['created_at']),
    responses: [
      for (final row in dashboardRows(json['responses']))
        (
          name: _name(dashboardObject(row['user'])),
          photo: dashboardPhoto(row['user']),
          optionIds: {
            for (final id in row['option_ids'] as List? ?? const [])
              if (id is String) id,
          },
          at: dashboardDate(row['at']),
        ),
    ],
  );
}

String _name(DashboardJson user) {
  final name = [
    dashboardText(user['first_name']),
    dashboardText(user['last_name']),
  ].where((part) => part.isNotEmpty).join(' ');
  return name.isEmpty ? dashboardText(user['email']) : name;
}
