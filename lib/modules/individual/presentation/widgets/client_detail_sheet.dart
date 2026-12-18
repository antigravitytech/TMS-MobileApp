import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/network_failure_localization.dart';
import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../authentication/domain/account.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/client_directory.dart';
import '../../domain/client_stage.dart';
import '../../domain/project_sharing.dart';
import 'client_widgets.dart';
import 'project_sharing_sheet.dart';
import '../../../../shared/widgets/tms_avatar.dart';

Future<void> showClientSheet(
  BuildContext context, {
  required String workspaceId,
  required ClientDirectoryEntry client,
  required Future<bool> Function(WorkspaceRecord, String) onStage,
  required bool live,
}) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _ClientDetail(
    workspaceId: workspaceId,
    client: client,
    live: live,
    onStage: onStage,
    openInvoices: () => WorkspaceSection.invoices.open(context),
    openChat: () => TmsRoute.conversation.open(context),
  ),
);

class _ClientDetail extends ConsumerStatefulWidget {
  const _ClientDetail({
    required this.workspaceId,
    required this.client,
    required this.live,
    required this.onStage,
    required this.openInvoices,
    required this.openChat,
  });

  final String workspaceId;
  final ClientDirectoryEntry client;
  final bool live;
  final Future<bool> Function(WorkspaceRecord, String) onStage;
  final VoidCallback openInvoices, openChat;

  @override
  ConsumerState<_ClientDetail> createState() => _ClientDetailState();
}

class _ClientDetailState extends ConsumerState<_ClientDetail> {
  bool saving = false, openingChat = false;

  Future<void> message(
    ClientDirectoryEntry client,
    Future<void> Function(ClientDirectoryEntry)? start,
  ) async {
    if (openingChat) return;
    if (start != null) {
      setState(() => openingChat = true);
      try {
        await start(client);
      } on Exception catch (error) {
        if (!mounted) return;
        final text = switch (error) {
          ClientMessageUnavailable.missingAccount => context.tr(
            'individual.sharing.message_needs_account',
          ),
          ClientMessageUnavailable.self => context.tr(
            'individual.sharing.message_self',
          ),
          AccountFailure(:final type) => type.localizedMessage(context),
          _ => context.tr('network.errors.unknown'),
        };
        designToast(context, text);
        setState(() => openingChat = false);
        return;
      }
    }
    if (!mounted) return;
    Navigator.pop(context);
    widget.openChat();
  }

  @override
  Widget build(BuildContext context) {
    final current = ref
        .watch(clientDirectoryProvider(widget.workspaceId))
        .where((entry) => entry.key == widget.client.key)
        .firstOrNull;
    final client = current ?? widget.client;
    final (initials, color) = clientFace(client);
    final record = current?.record;
    final projects = current?.collaborator?.projects ?? const <SharedProject>[];
    final start = widget.live
        ? ref.watch(openClientChatProvider(widget.workspaceId))
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            TmsAvatar(
              name: client.title,
              initials: initials,
              size: 52,
              color: color,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DesignTitle(client.title),
                  if (client.notes.isNotEmpty) DesignLabel(client.notes),
                  if (client.email.isNotEmpty &&
                      client.email != client.title &&
                      client.email != client.notes)
                    DesignLabel(client.email),
                ],
              ),
            ),
          ],
        ),
        if (record != null) ...[
          DesignLabel(context.tr('individual.stage')),
          KitSegment<String>(
            values: clientStages,
            selected: client.stage,
            label: (stage) => context.tr('individual.stages.$stage'),
            onChanged: (stage) async {
              if (saving || stage == client.stage) return;
              setState(() => saving = true);
              try {
                await widget.onStage(record, stage);
              } finally {
                if (mounted) setState(() => saving = false);
              }
            },
          ),
        ],
        if (widget.live) ...[
          if (projects.isNotEmpty)
            DesignLabel(context.tr('individual.sharing.shared_projects')),
          for (final access in projects)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(access.project.name),
              subtitle: Text(
                context.tr('individual.sharing.levels.${access.level.name}'),
              ),
              trailing: const Icon(TmsIcons.chevronNext),
              onTap: () => showProjectAccess(
                context,
                widget.workspaceId,
                access.project,
                email: client.email,
              ),
            ),
          DesignButton(
            context.tr('individual.sharing.share_project'),
            secondary: true,
            icon: TmsIcons.share,
            onPressed: () => chooseProjectToShare(
              context,
              widget.workspaceId,
              email: client.email,
            ),
          ),
          if (current?.chatUserId == null)
            DesignLabel(context.tr('individual.sharing.message_needs_account')),
        ],
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: DesignButton(
                context.tr('workspaces.sections.invoices.title'),
                secondary: true,
                onPressed: () {
                  Navigator.pop(context);
                  widget.openInvoices();
                },
              ),
            ),
            Expanded(
              child: DesignButton(
                context.tr('individual.message'),
                color: DesignColor.purple,
                onPressed:
                    openingChat || (widget.live && current?.chatUserId == null)
                    ? null
                    : () => message(client, start),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
