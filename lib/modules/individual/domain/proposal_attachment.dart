import 'dart:convert';

import 'package:html/parser.dart';

import 'proposal_document.dart';

class ProposalAttachment {
  const ProposalAttachment(this.id, {this.name, this.url});
  final String id;
  final String? name, url;
}

class ProposalUploadPolicy {
  const ProposalUploadPolicy(this.maxBytes, this.extensions);
  final int maxBytes;
  final Set<String> extensions;
}

enum ProposalEditError implements Exception {
  unsafeHtml,
  invalidMargins,
  unsupportedImage,
  imageTooLarge,
  filePicker,
}

const _attachmentSection = 'data-proposal-attachments';
const _attachmentId = 'data-proposal-file-id';
final _attachmentBlock = RegExp(
  '<div\\s+$_attachmentSection=(?:"1"|\'1\')\\s*>.*?</div\\s*>',
  dotAll: true,
  caseSensitive: false,
);

typedef ProposalContent = ({String html, List<ProposalAttachment> attachments});

/// Store our attachment names and stable image URLs in the HTML as well as
/// binding their IDs. Older reads can omit the dedicated file ID list.
ProposalContent splitProposalContent(ProposalDocument document) {
  final attachments = {
    for (final id in document.fileIds) id: ProposalAttachment(id),
  };
  final source = document.html;
  final body = source.replaceAllMapped(_attachmentBlock, (match) {
    final fragment = parseFragment(match[0]!);
    for (final section in fragment.children) {
      for (final row in section.children) {
        final id = row.attributes[_attachmentId];
        if (id == null || id.isEmpty) continue;
        final name = row.text.trim();
        attachments[id] = ProposalAttachment(
          id,
          name: name.isEmpty ? null : name,
          url: _stableImageUrl(row.querySelector('a')?.attributes['href'], id),
        );
      }
    }
    return '';
  });
  for (final id in embeddedProposalFileIds(body)) {
    attachments.putIfAbsent(id, () => ProposalAttachment(id));
  }
  return (html: body, attachments: attachments.values.toList(growable: false));
}

Set<String> embeddedProposalFileIds(String html) {
  final result = <String>{};
  for (final element in parseFragment(
    html,
  ).querySelectorAll('img[src], a[href]')) {
    final uri = Uri.tryParse(
      element.attributes['src'] ?? element.attributes['href'] ?? '',
    );
    if (uri == null) continue;
    final match = _fileViewPath.firstMatch(uri.path);
    if (match != null) result.add(match[1]!);
  }
  return result;
}

final _fileViewPath = RegExp(
  r'/file/view/([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})/?$',
);

String? _stableImageUrl(String? value, String id) {
  final uri = Uri.tryParse(value ?? '');
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      _fileViewPath.firstMatch(uri.path)?[1] != id) {
    return null;
  }
  return uri.toString();
}

String proposalHtmlWithAttachments(
  String html,
  List<ProposalAttachment> attachments,
) {
  final described = attachments.where((file) => file.name?.isNotEmpty == true);
  if (described.isEmpty) return html;
  const attribute = HtmlEscape(HtmlEscapeMode.attribute);
  const text = HtmlEscape(HtmlEscapeMode.element);
  final section = StringBuffer('<div $_attachmentSection="1">');
  for (final file in described) {
    final label = text.convert(file.name!);
    final stableUrl = _stableImageUrl(file.url, file.id);
    section.write('<p $_attachmentId="${attribute.convert(file.id)}">');
    section.write(
      stableUrl == null
          ? label
          : '<a href="${attribute.convert(stableUrl)}">$label</a>',
    );
    section.write('</p>');
  }
  section.write('</div>');
  final closingBody = RegExp(
    r'</body\s*>',
    caseSensitive: false,
  ).firstMatch(html);
  return closingBody == null
      ? '$html$section'
      : html.replaceRange(
          closingBody.start,
          closingBody.start,
          section.toString(),
        );
}

/// Disallow executable content when saving text edited as HTML.
bool proposalHtmlIsSafe(String html) {
  final tree = parseFragment(html);
  const blocked = {
    'script',
    'iframe',
    'object',
    'embed',
    'form',
    'base',
    'meta',
    'link',
    'svg',
    'math',
  };
  for (final element in tree.querySelectorAll('*')) {
    if (blocked.contains(element.localName)) return false;
    if (element.localName == 'style' && _externalCss.hasMatch(element.text)) {
      return false;
    }
    for (final entry in element.attributes.entries) {
      final attribute = entry.key.toString().toLowerCase();
      if (attribute.startsWith('on') ||
          {'srcdoc', 'srcset', 'formaction'}.contains(attribute)) {
        return false;
      }
      if (attribute == 'style' && _externalCss.hasMatch(entry.value)) {
        return false;
      }
      if (attribute == 'href' || attribute == 'src') {
        final uri = Uri.tryParse(
          entry.value.replaceAll(RegExp(r'[\x00-\x20]'), ''),
        );
        if (uri == null ||
            (uri.hasScheme &&
                !{'http', 'https', 'mailto', 'tel'}.contains(uri.scheme))) {
          return false;
        }
      }
    }
  }
  return true;
}

final _externalCss = RegExp(r'@import|url\s*\(', caseSensitive: false);
