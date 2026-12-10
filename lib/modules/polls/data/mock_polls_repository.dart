import '../domain/poll.dart';
import 'polls_repository.dart';

/// Preview polls kept in memory for this run.

/// Prefixes the preview rooms' ids, which are the chat names.
const mockPollRoom = 'local-chat:';

class MockPollsRepository implements PollsRepository {
  MockPollsRepository();

  final _polls = <String, List<Poll>>{};
  var _next = 0;

  List<Poll> _space(String workspaceId) => _polls.putIfAbsent(
    workspaceId,
    () => [
      Poll(
        id: 'preview-poll',
        question: 'Aso-ebi colour for the reunion?',
        options: const [
          (id: 'preview-a', label: 'Emerald green', votes: 6),
          (id: 'preview-b', label: 'Royal blue', votes: 2),
        ],
        multiple: false,
        closed: false,
        myVotes: const {},
        voters: 8,
        audience: 12,
        owner: false,
        author: 'Ibrahim Musa',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ],
  );

  ({List<Poll> space, int index}) _find(String pollId) {
    for (final space in _polls.values) {
      final index = space.indexWhere((poll) => poll.id == pollId);
      if (index >= 0) return (space: space, index: index);
    }
    throw StateError('No poll $pollId');
  }

  @override
  Future<List<Poll>> list(String workspaceId) async => [..._space(workspaceId)];

  @override
  Future<Poll> create(String workspaceId, PollDraft draft) async {
    final id = 'local-poll-${_next++}';
    final poll = Poll(
      id: id,
      question: draft.question,
      options: [
        for (final (i, label) in draft.options.indexed)
          (id: '$id-$i', label: label, votes: 0),
      ],
      multiple: draft.multiple,
      closed: false,
      myVotes: const {},
      voters: 0,
      audience: 12,
      owner: true,
      chat: draft.conversationId?.replaceFirst(mockPollRoom, '') ?? '',
      closesOn: draft.closesOn,
      createdAt: DateTime.now(),
    );
    _space(workspaceId).insert(0, poll);
    return poll;
  }

  @override
  Future<Poll> vote(String pollId, Set<String> optionIds) async {
    final (:space, :index) = _find(pollId);
    final poll = space[index];
    final voted = poll.copyWith(
      options: [
        for (final o in poll.options)
          (
            id: o.id,
            label: o.label,
            votes:
                (o.votes ?? 0) -
                (poll.myVotes.contains(o.id) ? 1 : 0) +
                (optionIds.contains(o.id) ? 1 : 0),
          ),
      ],
      myVotes: optionIds,
      voters: poll.voters + (poll.myVotes.isEmpty ? 1 : 0),
    );
    return space[index] = voted;
  }

  /// Closes an open poll and reopens a closed one, as the API does.
  @override
  Future<Poll> close(String pollId) async {
    final (:space, :index) = _find(pollId);
    return space[index] = space[index].copyWith(closed: !space[index].closed);
  }

  @override
  Future<void> delete(String pollId) async {
    final (:space, :index) = _find(pollId);
    space.removeAt(index);
  }
}

extension on Poll {
  Poll copyWith({
    List<PollOption>? options,
    Set<String>? myVotes,
    int? voters,
    bool? closed,
  }) => Poll(
    id: id,
    question: question,
    options: options ?? this.options,
    multiple: multiple,
    closed: closed ?? this.closed,
    myVotes: myVotes ?? this.myVotes,
    voters: voters ?? this.voters,
    audience: audience,
    owner: owner,
    author: author,
    chat: chat,
    closesOn: closesOn,
    createdAt: createdAt,
  );
}
