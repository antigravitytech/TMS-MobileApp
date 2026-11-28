import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/gigs_controller.dart';
import '../../data/gigs_repository.dart';

/// Picks a gig template and starts it, from outside the Gigs screen. The
/// Gigs screen loads the new gig the next time it opens.
Future<void> startGigFromTemplate(
  BuildContext context,
  WidgetRef ref,
  String workspaceId,
) async {
  final index = await designSheet<int>(
    context,
    title: context.tr('studio.start_gig'),
    builder: (sheet) => Column(
      children: [
        for (var i = 0; i < gigTemplateCount; i++)
          DesignTile(
            title: sheet.tr('studio.gigs.g$i.name'),
            subtitle: sheet.tr('studio.gigs.g$i.description'),
            icon: TmsIcons.work,
            onTap: () => Navigator.pop(sheet, i),
          ),
      ],
    ),
  );
  if (index == null || !context.mounted) return;
  final key = 'studio.gigs.g$index';
  final name = context.tr('$key.name');
  final draft = (
    name: name,
    description: context.tr('$key.description'),
    milestones: [for (var j = 0; j < 3; j++) context.tr('$key.m$j')],
    client: context.tr('individual.new_client'),
  );
  final saved = context.tr('studio.gig_started', namedArgs: {'name': name});
  final partly = context.tr('individual.gig.started_partly');
  final failed = context.tr('workspaces.try_again');
  String message;
  var started = false;
  try {
    await ref.read(gigsRepositoryProvider).start(workspaceId, draft);
    (message, started) = (saved, true);
  } on GigPartlySaved {
    (message, started) = (partly, true);
  } catch (_) {
    message = failed;
  }
  if (!context.mounted) return;
  designToast(context, message);
  if (started) WorkspaceSection.gigs.open(context);
}
