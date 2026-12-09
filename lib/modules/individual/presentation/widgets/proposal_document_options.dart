import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../files/domain/file_item.dart';
import '../../application/proposal_document_controller.dart';
import '../../domain/proposal_attachment.dart';
import '../../domain/proposal_page_layout.dart';

String proposalAttachmentLabel(
  BuildContext context,
  ProposalAttachment file,
  int index,
) =>
    file.name ??
    context.tr(
      'individual.proposal.attachment_number',
      namedArgs: {
        'number': NumberFormat.decimalPattern(
          context.locale.toString(),
        ).format(index + 1),
      },
    );

class ProposalAttachmentControls extends StatelessWidget {
  const ProposalAttachmentControls({
    super.key,
    required this.opened,
    required this.onChoose,
    required this.onUpload,
    required this.onRemove,
  });
  final OpenProposal opened;
  final VoidCallback onChoose, onUpload;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final attachments = opened.content.attachments;
    final embedded = attachments.isEmpty
        ? const <String>{}
        : embeddedProposalFileIds(opened.content.html);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        DesignTitle(context.tr('individual.proposal.attachments')),
        for (final (index, file) in attachments.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(TmsIcons.attachment),
            title: Text(proposalAttachmentLabel(context, file, index)),
            subtitle: embedded.contains(file.id)
                ? Text(context.tr('individual.proposal.embedded_file'))
                : null,
            trailing: IconButton(
              tooltip: context.tr('individual.proposal.remove_file'),
              icon: const Icon(TmsIcons.close),
              onPressed: opened.busy || embedded.contains(file.id)
                  ? null
                  : () => onRemove(file.id),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DesignButton(
              context.tr('individual.proposal.workspace_file'),
              secondary: true,
              icon: TmsIcons.folderOpen,
              onPressed: opened.busy ? null : onChoose,
            ),
            DesignButton(
              context.tr('individual.proposal.upload_image'),
              secondary: true,
              icon: TmsIcons.gallery,
              onPressed: opened.busy ? null : onUpload,
            ),
          ],
        ),
        if (opened.uploading) const LinearProgressIndicator(),
      ],
    );
  }
}

Future<FileItem?> pickProposalWorkspaceFile(
  BuildContext context,
  Set<String> attached,
  String Function(BuildContext, Object?) errorLabel,
) => designSheet<FileItem>(
  context,
  title: context.tr('individual.proposal.workspace_file'),
  builder: (_) => Consumer(
    builder: (sheet, ref, _) => ref
        .watch(proposalWorkspaceFilesProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              DesignLabel(errorLabel(sheet, error)),
              DesignButton(
                sheet.tr('workspaces.try_again'),
                onPressed: () => ref.invalidate(proposalWorkspaceFilesProvider),
              ),
            ],
          ),
          data: (files) {
            final available = files
                .where((file) => !attached.contains(file.id))
                .toList();
            return Column(
              children: [
                if (available.isEmpty)
                  DesignLabel(
                    sheet.tr('individual.proposal.no_workspace_files'),
                  ),
                for (final file in available)
                  ListTile(
                    leading: const Icon(TmsIcons.file),
                    title: Text(file.name),
                    onTap: () => Navigator.pop(sheet, file),
                  ),
              ],
            );
          },
        ),
  ),
);

typedef ProposalMarginSelection = ({ProposalMargins? margins});

Future<ProposalMarginSelection?> editProposalMargins(
  BuildContext context,
  Map<String, Object?> layout,
) => designSheet<ProposalMarginSelection>(
  context,
  title: context.tr('individual.proposal.pdf_margins'),
  builder: (_) => _MarginForm(layout: layout),
);

class _MarginForm extends StatefulWidget {
  const _MarginForm({required this.layout});
  final Map<String, Object?> layout;

  @override
  State<_MarginForm> createState() => _MarginFormState();
}

class _MarginFormState extends State<_MarginForm> {
  final values = <ProposalEdge, String>{};
  bool invalid = false;

  void apply(NumberFormat number, ProposalMargins initial) {
    double? numeric(String input) {
      final value = input.trim().replaceAll(number.symbols.DECIMAL_SEP, '.');
      if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value)) return null;
      return double.tryParse(value);
    }

    final margins = ProposalMargins({
      for (final edge in ProposalEdge.values)
        edge: values.containsKey(edge)
            ? numeric(values[edge]!) ?? double.nan
            : initial.values[edge]!,
    });
    if (!margins.fits(widget.layout)) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop<ProposalMarginSelection>(context, (margins: margins));
  }

  @override
  Widget build(BuildContext context) {
    final custom = ProposalMargins.fromLayout(widget.layout);
    final initial = custom ?? ProposalMargins.defaultFor(widget.layout);
    final number = NumberFormat('0.##', context.locale.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final pair in [
          [ProposalEdge.top, ProposalEdge.right],
          [ProposalEdge.bottom, ProposalEdge.left],
        ])
          Row(
            spacing: 10,
            children: [
              for (final edge in pair)
                Expanded(
                  child: DesignField(
                    label: context.tr(
                      'individual.proposal.margins.${edge.name}',
                    ),
                    initialValue: number.format(initial.values[edge]!),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (value) => values[edge] = value,
                  ),
                ),
            ],
          ),
        if (invalid)
          DesignLabel(context.tr('individual.proposal.errors.invalidMargins')),
        DesignButton(
          context.tr('individual.proposal.apply_margins'),
          onPressed: () => apply(number, initial),
        ),
        if (custom != null)
          DesignButton(
            context.tr('individual.proposal.reset_margins'),
            secondary: true,
            onPressed: () => Navigator.pop<ProposalMarginSelection>(context, (
              margins: null,
            )),
          ),
      ],
    );
  }
}
