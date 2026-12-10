import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/network_failure_localization.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../workspace/application/workspace_writer.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_document.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/proposal_document_controller.dart';
import '../../domain/proposal_attachment.dart';
import '../../domain/proposal_page_layout.dart';
import 'proposal_document_options.dart';
import 'proposal_html_editor.dart';

Future<void> showLiveProposal(
  BuildContext context,
  String workspaceId, {
  WorkspaceRecord? record,
}) => designSheet<void>(
  context,
  title: record?.title ?? WorkspaceSection.proposals.addLabel(context),
  builder: (_) => _LiveProposalSheet(args: (workspaceId, record)),
);

class _LiveProposalSheet extends ConsumerStatefulWidget {
  const _LiveProposalSheet({required this.args});
  final ProposalEditorArgs args;

  @override
  ConsumerState<_LiveProposalSheet> createState() => _LiveProposalSheetState();
}

class _LiveProposalSheetState extends ConsumerState<_LiveProposalSheet> {
  String title = '', client = '';
  bool attempted = false;

  WorkspaceRecord draft() => WorkspaceRecord(
    id: '',
    section: WorkspaceSection.proposals,
    title: title.trim(),
    person: client.trim(),
  );

  String message(BuildContext context, Object? error) => switch (error) {
    ProposalEditError() => context.tr(
      'individual.proposal.errors.${error.name}',
    ),
    AccountFailure(:final type) => type.localizedMessage(context),
    WorkspaceChangeUnavailable() => context.tr('workspaces.change_unavailable'),
    _ => context.tr('workspaces.try_again'),
  };

  Future<void> submit(OpenProposal opened) async {
    final record = opened.record ?? draft();
    if (record.title.isEmpty) {
      setState(() => attempted = true);
      return;
    }
    try {
      await ref
          .read(proposalDocumentControllerProvider(widget.args).notifier)
          .save(record);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) designToast(context, message(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = proposalDocumentControllerProvider(widget.args);
    final state = ref.watch(provider);
    final opened = state.value;
    if (opened == null) {
      return state.hasError
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                DesignLabel(message(context, state.error)),
                DesignButton(
                  context.tr('workspaces.try_again'),
                  onPressed: () => ref.invalidate(provider),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator());
    }
    final actions = ref.read(provider.notifier);
    final record = opened.record ?? draft();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.args.$2 == null && opened.record == null) ...[
          DesignField(
            label: context.tr('common.title'),
            onChanged: (value) => setState(() => title = value),
          ),
          DesignField(
            label: context.tr('workspaces.client'),
            onChanged: (value) => setState(() => client = value),
          ),
          if (attempted && record.title.isEmpty)
            DesignLabel(context.tr('workspaces.required_title')),
        ],
        ProposalHtmlEditor(
          html: opened.content.html,
          enabled: !opened.saving,
          onChanged: actions.editHtml,
        ),
        ProposalAttachmentControls(
          opened: opened,
          onChoose: () async {
            final selected = await pickProposalWorkspaceFile(context, {
              for (final file in opened.content.attachments) file.id,
            }, message);
            if (mounted && selected != null) {
              actions.attachWorkspaceFile(selected);
            }
          },
          onUpload: () async {
            try {
              await actions.uploadImage();
            } on Exception catch (error) {
              if (context.mounted) {
                designToast(context, message(context, error));
              }
            }
          },
          onRemove: actions.removeAttachment,
        ),
        DesignButton(
          context.tr(
            ProposalMargins.fromLayout(opened.layout) == null
                ? 'individual.proposal.pdf_margins'
                : 'individual.proposal.custom_margins',
          ),
          secondary: true,
          onPressed: opened.saving
              ? null
              : () async {
                  final selection = await editProposalMargins(
                    context,
                    opened.layout,
                  );
                  if (mounted && selection != null) {
                    actions.setMargins(selection.margins);
                  }
                },
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: opened.busy ? null : () => submit(opened),
        ),
        DesignButton(
          context.tr('workspaces.doc.preview'),
          secondary: true,
          onPressed: opened.saving
              ? null
              : () => designSheet<void>(
                  context,
                  title: context.tr('workspaces.doc.preview'),
                  builder: (_) => WorkspaceDocumentPreview(
                    pageLayout: opened.layout,
                    richHtml: opened.content.html,
                    attachmentNames: [
                      for (final (i, file)
                          in opened.content.attachments.indexed)
                        proposalAttachmentLabel(context, file, i),
                    ],
                    record: record,
                  ),
                ),
        ),
      ],
    );
  }
}
