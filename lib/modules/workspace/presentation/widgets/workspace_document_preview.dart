part of 'workspace_document.dart';

class WorkspaceDocumentPreview extends StatefulWidget {
  const WorkspaceDocumentPreview({
    super.key,
    required this.record,
    this.pageLayout,
    this.richHtml,
    this.attachmentNames = const [],
  });
  final WorkspaceRecord record;
  final Map<String, Object?>? pageLayout;
  final String? richHtml;
  final List<String> attachmentNames;

  @override
  State<WorkspaceDocumentPreview> createState() =>
      _WorkspaceDocumentPreviewState();
}

class _WorkspaceDocumentPreviewState extends State<WorkspaceDocumentPreview> {
  final previewKey = GlobalKey();
  bool saving = false;

  PdfPageFormat get _pageFormat =>
      proposalPageFormat(widget.pageLayout ?? const {});

  List<String> _lines(BuildContext context) {
    final r = widget.record, f = r.fields;
    final invoice = r.section == WorkspaceSection.invoices;
    return [
      if ((f['invoiceFrom'] ?? '').isNotEmpty) f['invoiceFrom']!,
      if ((f['fromDetails'] ?? '').isNotEmpty) f['fromDetails']!,
      if (r.person.isNotEmpty)
        context.tr('workspaces.doc.for_client', namedArgs: {'name': r.person}),
      if ((f['clientDetails'] ?? '').isNotEmpty) f['clientDetails']!,
      if (r.date != null)
        context.tr(
          'workspaces.doc.due',
          namedArgs: {
            'date': MaterialLocalizations.of(context).formatMediumDate(r.date!),
          },
        ),
      if (!invoice &&
          widget.richHtml == null &&
          (f['documentBody'] ?? '').isNotEmpty)
        ...f['documentBody']!.split('\n'),
      for (final line in r.invoiceLines)
        '${line.description}\n${invoiceLineTotal(context, line)}',
      if (invoice &&
          r.invoiceLines.isNotEmpty &&
          ((f['discount'] ?? '').isNotEmpty || (f['tax'] ?? '').isNotEmpty))
        context.tr(
          'workspaces.doc.subtotal',
          namedArgs: {
            'amount': workspaceAmount(
              context,
              r.invoiceLines.fold(0, (n, l) => n + l.total),
            ),
          },
        ),
      for (final k in ['discount', 'tax'])
        if ((f[k] ?? '').isNotEmpty)
          '${context.tr('workspaces.fields.$k')} · ${f[k]}',
      if (invoice)
        context.tr(
          'workspaces.invoice_total',
          namedArgs: {'amount': workspaceAmount(context, r.amount)},
        )
      else if (r.amount > 0)
        '${workspaceAmount(context, r.amount)} · ${context.tr('workspaces.period.${f['billingPeriod'] ?? 'once'}')}',
      if ((f['paymentDetails'] ?? '').isNotEmpty) f['paymentDetails']!,
      if (r.notes.isNotEmpty) r.notes,
    ];
  }

  Color get accent =>
      documentAccents.elementAtOrNull(
        int.tryParse(widget.record.fields['accent'] ?? '') ?? 0,
      ) ??
      documentAccents.first;
  Future<void> _export(bool pdf) async {
    if (saving) return;
    final r = widget.record, lines = _lines(context);
    final kind = context.tr(
      r.section == WorkspaceSection.invoices
          ? 'workspaces.doc.invoice'
          : 'workspaces.doc.proposal',
    );
    final attachmentTitle = context.tr('individual.proposal.attachments');
    setState(() => saving = true);
    try {
      late Uint8List bytes;
      if (pdf) {
        final font = pw.Font.ttf(
          await rootBundle.load('assets/fonts/Inter.ttf'),
        );
        final doc = pw.Document();
        final style = r.fields['style'] ?? 'modern';
        final blocks = proposalBlocks(widget.richHtml ?? '');
        doc.addPage(
          pw.MultiPage(
            theme: widget.richHtml == null
                ? pw.ThemeData.withFont(base: font, bold: font)
                : pw.ThemeData.withFont(
                    base: font,
                    bold: pw.Font.helveticaBold(),
                    italic: pw.Font.helveticaOblique(),
                    boldItalic: pw.Font.helveticaBoldOblique(),
                    fontFallback: [font],
                  ),
            pageFormat: _pageFormat,
            build: (_) => [
              if (style != 'minimal')
                pw.Container(
                  height: style == 'bold' ? 18 : 4,
                  color: PdfColor.fromInt(accent.toARGB32()),
                ),
              pw.SizedBox(height: 16),
              pw.Text(kind),
              pw.Header(level: 0, text: r.title),
              for (final line in lines) ...[
                if (r.section == WorkspaceSection.proposals)
                  ProposalParagraph(line).pdf
                else
                  pw.Paragraph(text: line),
                pw.SizedBox(height: 3),
              ],
              for (final block in blocks) ...[
                block.pdf,
                pw.SizedBox(height: 5),
              ],
              if (widget.attachmentNames.isNotEmpty) ...[
                pw.Header(level: 1, text: attachmentTitle),
                for (final name in widget.attachmentNames)
                  pw.Paragraph(text: name),
              ],
            ],
          ),
        );
        bytes = await doc.save();
      } else {
        await Scrollable.ensureVisible(previewKey.currentContext!);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        final boundary =
            previewKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final ratio = (6000 / boundary.size.height).clamp(.1, 2.0);
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      }
      if (!mounted) return;
      final filename = r.title
          .replaceAll(RegExp(r'[^\p{L}\p{N}._ -]', unicode: true), '_')
          .trim();
      final uri = await MediaService.saveDocument(
        fileName:
            '${filename.isEmpty ? r.id : filename}.${pdf ? 'pdf' : 'png'}',
        bytes: bytes,
        mimeType: pdf ? 'application/pdf' : 'image/png',
      );
      if (mounted && uri != null) {
        designToast(context, context.tr('workspaces.doc.exported'));
      }
    } catch (_) {
      if (mounted) {
        designToast(context, context.tr('workspaces.doc.export_failed'));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record, style = r.fields['style'] ?? 'modern';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        RepaintBoundary(
          key: previewKey,
          child: ColoredBox(
            color: Colors.white,
            child: DefaultTextStyle(
              style: const TextStyle(
                fontFamily: 'Inter',
                color: DesignColor.ink,
                fontSize: 13,
                height: 1.5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (style != 'minimal')
                    Container(height: style == 'bold' ? 20 : 5, color: accent),
                  Padding(
                    padding: const EdgeInsets.all(21),
                    child: Column(
                      crossAxisAlignment: style == 'classic'
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Text(
                          context.tr(
                            r.section == WorkspaceSection.invoices
                                ? 'workspaces.doc.invoice'
                                : 'workspaces.doc.proposal',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          r.title,
                          style: TextStyle(
                            fontSize: style == 'bold' ? 30 : 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Divider(color: Color(0xffdedee4)),
                        for (final line in _lines(context))
                          if (r.section == WorkspaceSection.proposals)
                            ProposalParagraph(line).preview
                          else
                            Text(line),
                        for (final block in proposalBlocks(
                          widget.richHtml ?? '',
                        ))
                          block.preview,
                        if (widget.attachmentNames.isNotEmpty) ...[
                          Text(
                            context.tr('individual.proposal.attachments'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          for (final name in widget.attachmentNames) Text(name),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final pdf in [true, false])
              DesignButton(
                context.tr(
                  pdf ? 'workspaces.doc.save_pdf' : 'workspaces.doc.save_image',
                ),
                icon: TmsIcons.file,
                secondary: !pdf,
                onPressed: saving ? null : () => _export(pdf),
              ),
          ],
        ),
      ],
    );
  }
}
