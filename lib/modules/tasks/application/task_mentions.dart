import 'package:flutter/services.dart' show TextEditingValue, TextSelection;

import '../domain/task.dart';

/// An `@name` being typed: what follows the `@`, and where the `@` is.
typedef MentionQuery = ({String query, int start});

/// The `@` word ending at the cursor in [value], or null when the cursor
/// isn't in one. The `@` must start the text or follow a space.
MentionQuery? mentionAt(TextEditingValue value) {
  final cursor = value.selection.baseOffset;
  if (cursor < 0 || cursor > value.text.length) return null;
  final match = RegExp(
    r'(^|\s)@([^\s@]{0,30})$',
  ).firstMatch(value.text.substring(0, cursor));
  if (match == null) return null;
  return (query: match[2]!, start: match.start + match[1]!.length);
}

/// People whose name matches [query], the best ones first, at most [limit].
List<TaskPerson> mentionMatches(
  Iterable<TaskPerson> people,
  String query, {
  int limit = 6,
}) {
  final q = query.trim().toLowerCase();
  final named = people.where((p) => p.name.trim().isNotEmpty);
  final starts = <TaskPerson>[], contains = <TaskPerson>[];
  for (final p in named) {
    final name = p.name.toLowerCase();
    if (q.isEmpty || name.split(' ').any((w) => w.startsWith(q))) {
      starts.add(p);
    } else if (name.contains(q)) {
      contains.add(p);
    }
  }
  return [...starts, ...contains].take(limit).toList();
}

/// [value] with the `@` word at [at] replaced by `@Name `, the cursor after.
TextEditingValue insertMention(
  TextEditingValue value,
  MentionQuery at,
  TaskPerson person,
) {
  final cursor = value.selection.baseOffset;
  final inserted = '@${person.name} ';
  final text = value.text.replaceRange(at.start, cursor, inserted);
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: at.start + inserted.length),
  );
}

/// Ids of the [picked] people whose `@Name` is still in [text], so a
/// mention deleted before sending isn't notified.
List<String> mentionedIds(String text, Iterable<TaskPerson> picked) => [
  for (final p in {for (final p in picked) p.id: p}.values)
    if (text.contains('@${p.name}')) p.id,
];
