import 'package:material_ui/material_ui.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Render document markup as native text. Resources in the markup are never
/// fetched by the preview.
List<ProposalBlock> proposalBlocks(String html) {
  final blocks = <ProposalBlock>[];
  final buffer = <_Run>[];

  void flush({_Style style = const _Style(), int indent = 0}) {
    if (buffer.isEmpty) return;
    blocks.add(ProposalBlock._(List.of(buffer), style, indent));
    buffer.clear();
  }

  void inline(dom.Node node, _Style style) {
    if (node is dom.Text) {
      buffer.add(_Run(node.data.replaceAll(RegExp(r'\s+'), ' '), style));
    } else if (node is dom.Element && !_hidden.contains(node.localName)) {
      final format = style.forElement(node);
      switch (node.localName) {
        case 'br':
          buffer.add(_Run('\n', format));
        case 'img':
          final alt = node.attributes['alt'];
          if (alt?.isNotEmpty == true) buffer.add(_Run(alt!, format));
        default:
          for (final child in node.nodes) {
            inline(child, format);
          }
      }
    }
  }

  void walk(Iterable<dom.Node> nodes, _Style inherited, [int indent = 0]) {
    for (final node in nodes) {
      if (node is! dom.Element) {
        if (node is dom.Text &&
            (node.data.trim().isNotEmpty || buffer.isNotEmpty)) {
          inline(node, inherited);
        }
        continue;
      }
      if (_hidden.contains(node.localName)) continue;
      final style = inherited.forElement(node);
      switch (node.localName) {
        case 'ul' || 'ol':
          flush(style: inherited, indent: indent);
          int number = int.tryParse(node.attributes['start'] ?? '') ?? 1;
          for (final item in node.children.where(
            (child) => child.localName == 'li',
          )) {
            final marker = node.localName == 'ol' ? '${number++}. ' : '• ';
            buffer.add(_Run(marker, style));
            final paragraph = item.children.singleOrNull;
            if (paragraph != null &&
                paragraph.localName == 'p' &&
                item.nodes.length == 1) {
              walk(paragraph.nodes, style.forElement(paragraph), indent + 1);
            } else {
              walk(item.nodes, style, indent + 1);
            }
            flush(style: style, indent: indent + 1);
          }
        case 'table' || 'thead' || 'tbody' || 'section' || 'article' || 'div':
          flush(style: inherited, indent: indent);
          walk(node.nodes, style, indent);
          flush(style: style, indent: indent);
        case 'tr':
          flush(style: inherited, indent: indent);
          for (final (index, cell) in node.children.indexed) {
            if (index != 0) buffer.add(_Run('  |  ', style));
            inline(cell, style);
          }
          flush(style: style, indent: indent);
        case 'p' ||
            'h1' ||
            'h2' ||
            'h3' ||
            'h4' ||
            'h5' ||
            'h6' ||
            'blockquote' ||
            'pre' ||
            'figure' ||
            'figcaption':
          flush(style: inherited, indent: indent);
          walk(node.nodes, style, indent);
          flush(style: style, indent: indent);
        default:
          inline(node, inherited);
      }
    }
  }

  walk(parseFragment(html).nodes, const _Style());
  flush();
  return blocks;
}

const _hidden = {
  'script',
  'style',
  'iframe',
  'object',
  'embed',
  'head',
  'template',
  'svg',
  'math',
};

class ProposalBlock {
  const ProposalBlock._(this._runs, this._style, this.indent);
  final List<_Run> _runs;
  final _Style _style;
  final int indent;

  Widget get preview => Padding(
    padding: EdgeInsetsDirectional.only(start: indent.clamp(0, 5) * 14.0),
    child: Text.rich(
      TextSpan(
        children: [
          for (final run in _runs)
            TextSpan(text: run.text, style: run.style.flutterStyle),
        ],
      ),
      textAlign: _style.alignment,
    ),
  );

  pw.Widget get pdf => pw.RichText(
    overflow: pw.TextOverflow.span,
    text: pw.TextSpan(
      children: [
        if (indent > 1) pw.TextSpan(text: '    ' * (indent - 1).clamp(0, 4)),
        for (final run in _runs)
          pw.TextSpan(text: run.text, style: run.style.pdfStyle),
      ],
    ),
    textAlign: switch (_style.alignment) {
      TextAlign.center => pw.TextAlign.center,
      TextAlign.right || TextAlign.end => pw.TextAlign.right,
      TextAlign.justify => pw.TextAlign.justify,
      _ => pw.TextAlign.left,
    },
  );
}

class _Run {
  const _Run(this.text, this.style);
  final String text;
  final _Style style;
}

class _Style {
  const _Style({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.size,
    this.color,
    this.alignment = TextAlign.start,
  });
  final bool bold, italic, underline, strike;
  final double? size;
  final Color? color;
  final TextAlign alignment;

  _Style forElement(dom.Element element) {
    final css = <String, String>{};
    for (final declaration in (element.attributes['style'] ?? '').split(';')) {
      final parts = declaration.split(':');
      if (parts.length == 2) {
        css[parts.first.trim().toLowerCase()] = parts.last.trim().toLowerCase();
      }
    }
    final tag = element.localName;
    final fontSize = css['font-size'];
    final number = double.tryParse(
      fontSize?.replaceFirst(RegExp(r'(px|pt)$'), '') ?? '',
    );
    final heading = switch (tag) {
      'h1' => 25.0,
      'h2' => 21.0,
      'h3' => 18.0,
      'h4' || 'h5' || 'h6' => 15.0,
      _ => null,
    };
    final decoration =
        css['text-decoration'] ?? css['text-decoration-line'] ?? '';
    final hexColor = css['color'] ?? element.attributes['color'];
    return _Style(
      bold:
          bold ||
          heading != null ||
          {'strong', 'b', 'th'}.contains(tag) ||
          css['font-weight'] == 'bold' ||
          (int.tryParse(css['font-weight'] ?? '') ?? 0) >= 600,
      italic:
          italic ||
          {'blockquote', 'em', 'i'}.contains(tag) ||
          css['font-style'] == 'italic',
      underline:
          underline ||
          tag == 'u' ||
          tag == 'a' ||
          decoration.contains('underline'),
      strike:
          strike ||
          {'s', 'del', 'strike'}.contains(tag) ||
          decoration.contains('line-through'),
      size: number != null && number.isFinite
          ? number.clamp(8, 40).toDouble()
          : heading ?? size,
      color: _parseColor(hexColor) ?? color,
      alignment: switch (css['text-align'] ?? element.attributes['align']) {
        'center' => TextAlign.center,
        'right' || 'end' => TextAlign.right,
        'left' || 'start' => TextAlign.left,
        'justify' => TextAlign.justify,
        _ => alignment,
      },
    );
  }

  TextStyle get flutterStyle => TextStyle(
    fontWeight: bold ? FontWeight.bold : null,
    fontStyle: italic ? FontStyle.italic : null,
    fontSize: size,
    color: color,
    decoration: TextDecoration.combine([
      if (underline) TextDecoration.underline,
      if (strike) TextDecoration.lineThrough,
    ]),
  );

  pw.TextStyle get pdfStyle => pw.TextStyle(
    fontWeight: bold ? pw.FontWeight.bold : null,
    fontStyle: italic ? pw.FontStyle.italic : null,
    fontSize: size ?? 11,
    color: color == null ? null : PdfColor.fromInt(color!.toARGB32()),
    decoration: pw.TextDecoration.combine([
      if (underline) pw.TextDecoration.underline,
      if (strike) pw.TextDecoration.lineThrough,
    ]),
  );
}

Color? _parseColor(String? hex) {
  if (hex == null ||
      !RegExp(r'^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$').hasMatch(hex)) {
    return null;
  }
  var digits = hex.substring(1);
  if (digits.length == 3) {
    digits = digits.split('').map((digit) => '$digit$digit').join();
  }
  return Color(0xff000000 | int.parse(digits, radix: 16));
}
