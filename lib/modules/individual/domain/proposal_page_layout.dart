import 'package:pdf/pdf.dart';

enum ProposalEdge { top, right, bottom, left }

class ProposalMargins {
  const ProposalMargins(this.values);
  final Map<ProposalEdge, double> values;

  static ProposalMargins? fromLayout(Map<String, Object?> layout) {
    final raw = layout['margin_mm'];
    if (raw is! Map) return null;
    final values = <ProposalEdge, double>{};
    for (final edge in ProposalEdge.values) {
      final value = raw[edge.name];
      if (value is! num || !value.isFinite || value < 0) return null;
      values[edge] = value.toDouble();
    }
    final margins = ProposalMargins(values);
    return margins.fits(layout) ? margins : null;
  }

  static ProposalMargins defaultFor(Map<String, Object?> layout) {
    final format = _paper(layout);
    return ProposalMargins({
      ProposalEdge.top: format.marginTop / PdfPageFormat.mm,
      ProposalEdge.right: format.marginRight / PdfPageFormat.mm,
      ProposalEdge.bottom: format.marginBottom / PdfPageFormat.mm,
      ProposalEdge.left: format.marginLeft / PdfPageFormat.mm,
    });
  }

  bool fits(Map<String, Object?> layout) {
    final page = _paper(layout);
    final top = values[ProposalEdge.top];
    final right = values[ProposalEdge.right];
    final bottom = values[ProposalEdge.bottom];
    final left = values[ProposalEdge.left];
    if ([
      top,
      right,
      bottom,
      left,
    ].any((value) => value == null || !value.isFinite || value < 0)) {
      return false;
    }
    // Leave space for the largest font size supported by the renderer.
    return (left! + right!) * PdfPageFormat.mm + 44 <= page.width &&
        (top! + bottom!) * PdfPageFormat.mm + 48 <= page.height;
  }

  Map<String, Object?> applyTo(Map<String, Object?> layout) => {
    ...layout,
    'margin_mm': {
      for (final entry in values.entries) entry.key.name: entry.value,
    },
  };
}

PdfPageFormat _paper(Map<String, Object?> layout) {
  final format = switch (layout['size']) {
    'a3' => PdfPageFormat.a3,
    'a5' => PdfPageFormat.a5,
    'letter' => PdfPageFormat.letter,
    'legal' => PdfPageFormat.legal,
    _ => PdfPageFormat.a4,
  };
  return layout['orientation'] == 'landscape' ? format.landscape : format;
}

PdfPageFormat proposalPageFormat(Map<String, Object?> layout) {
  final page = _paper(layout);
  final margins = ProposalMargins.fromLayout(layout);
  if (margins == null) return page;
  double points(ProposalEdge edge) => margins.values[edge]! * PdfPageFormat.mm;
  return page.copyWith(
    marginTop: points(ProposalEdge.top),
    marginRight: points(ProposalEdge.right),
    marginBottom: points(ProposalEdge.bottom),
    marginLeft: points(ProposalEdge.left),
  );
}
