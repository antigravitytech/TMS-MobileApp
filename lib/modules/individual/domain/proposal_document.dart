import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart';

class ProposalDocument {
  const ProposalDocument({
    required this.html,
    required this.layout,
    this.fileIds = const [],
  });

  const ProposalDocument.blank()
    : this(
        html: '',
        layout: const {
          'size': 'a4',
          'orientation': 'portrait',
          'margins': 'normal',
        },
      );

  final String html;
  final Map<String, Object?> layout;
  final List<String> fileIds;

  ProposalDocument copyWith({
    String? html,
    Map<String, Object?>? layout,
    List<String>? fileIds,
  }) => ProposalDocument(
    html: html ?? this.html,
    layout: layout ?? this.layout,
    fileIds: fileIds ?? this.fileIds,
  );

  ProposalDocument withText(String text) => ProposalDocument(
    html: proposalHtml(text),
    layout: layout,
    fileIds: fileIds,
  );
}

/// The native editor's text and a flag for markup it cannot round-trip.
({String text, bool editable}) proposalText(String html) {
  final fragment = parseFragment(html);
  var editable = true;
  final lines = <String>[];

  String unsupported(Element node) {
    editable = false;
    return node.text;
  }

  String inline(Node node) {
    if (node is Text) return node.data;
    if (node is! Element) return '';
    if (node.attributes.isNotEmpty) editable = false;
    final body = node.nodes.map(inline).join();
    return switch (node.localName) {
      'strong' || 'b' => '**$body**',
      'em' || 'i' => '*$body*',
      'br' => '\n',
      _ => unsupported(node),
    };
  }

  for (final node in fragment.nodes) {
    if (node is Text) {
      if (node.data.trim().isNotEmpty) lines.add(node.data);
      continue;
    }
    if (node is! Element) continue;
    if (node.attributes.isNotEmpty) editable = false;
    switch (node.localName) {
      case 'h1' || 'h2' || 'p' || 'blockquote':
        final body = node.nodes.map(inline).join();
        lines.add(switch (node.localName) {
          'h1' || 'h2' => '## $body',
          'blockquote' => '> $body',
          _ => body == '\n' ? '' : body,
        });
      default:
        lines.add(unsupported(node));
    }
  }
  return (text: lines.join('\n'), editable: editable);
}

String proposalHtml(String text) {
  const escape = HtmlEscape(HtmlEscapeMode.element);
  final formats = RegExp(r'\*\*(.+?)\*\*|\*([^*]+?)\*');
  return text.split('\n').map((line) {
    if (line.isEmpty) return '<p><br></p>';
    final (tag, body) = switch (line) {
      String() when line.startsWith('## ') => ('h2', line.substring(3)),
      String() when line.startsWith('> ') => ('blockquote', line.substring(2)),
      _ => ('p', line),
    };
    final content = body.splitMapJoin(
      formats,
      onMatch: (match) {
        final tag = match[1] == null ? 'em' : 'strong';
        return '<$tag>${escape.convert(match[1] ?? match[2]!)}</$tag>';
      },
      onNonMatch: escape.convert,
    );
    return '<$tag>$content</$tag>';
  }).join();
}
