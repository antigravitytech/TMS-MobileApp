/// One choice on a poll and how many votes it has; [votes] is null while
/// the results are hidden from the caller.
typedef PollOption = ({String id, String label, int? votes});

/// Who voted for what, which only the poll's creator sees.
typedef PollResponse = ({
  String name,
  String? photo,
  Set<String> optionIds,
  DateTime? at,
});

/// A workspace poll from the `/poll/` API: made on the Poll page or posted
/// into a chat, with the caller's own votes.
class Poll {
  const Poll({
    required this.id,
    required this.question,
    required this.options,
    required this.multiple,
    required this.closed,
    required this.myVotes,
    required this.voters,
    required this.audience,
    required this.owner,
    this.author = '',
    this.chat = '',
    this.closesOn,
    this.createdAt,
    this.responses = const [],
  });

  final String id, question;
  final List<PollOption> options;
  final bool multiple, closed;

  /// Option ids the caller voted for.
  final Set<String> myVotes;

  /// People who voted, out of [audience] who can.
  final int voters, audience;

  /// The caller made it, so may close or delete it.
  final bool owner;

  /// Who made it, and the chat it was posted in (empty when none).
  final String author, chat;
  final DateTime? closesOn, createdAt;
  final List<PollResponse> responses;

  /// The vote counts are shared with the caller.
  bool get results => options.any((o) => o.votes != null);
  int get totalVotes => options.fold(0, (sum, o) => sum + (o.votes ?? 0));

  /// Still open and the caller hasn't voted.
  bool get needsMyVote => !closed && myVotes.isEmpty;
}

/// The "Start a new poll" form, as `/poll/create-poll/` takes it.
typedef PollDraft = ({
  String question,
  List<String> options,
  bool multiple,
  String? conversationId,
  DateTime? closesOn,
});

/// A group chat or channel a new poll can be posted in.
typedef PollRoom = ({String id, String name, bool channel});

/// Why a poll can't be saved yet.
enum PollInputError implements Exception { question, options }

/// The Poll page's filters, as on the web.
enum PollFilter { all, vote, mine }

/// Checks [draft] the way the web form does: a question of at least three
/// characters and two to ten distinct options.
PollDraft validPollDraft(PollDraft draft) {
  final question = draft.question.trim();
  if (question.length < 3) throw PollInputError.question;
  final options = [
    for (final option in draft.options)
      if (option.trim().isNotEmpty) option.trim(),
  ];
  final distinct = {for (final option in options) option.toLowerCase()};
  if (options.length < 2 ||
      options.length > 10 ||
      distinct.length != options.length) {
    throw PollInputError.options;
  }
  return (
    question: question,
    options: options,
    multiple: draft.multiple,
    conversationId: draft.conversationId,
    closesOn: draft.closesOn,
  );
}
