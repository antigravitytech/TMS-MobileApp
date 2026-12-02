import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/network_failure_localization.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../authentication/domain/account.dart';
import '../../application/project_sharing_controller.dart';
import '../../domain/project_sharing.dart';

part 'project_share_entry_sheet.dart';

Future<void> chooseProjectToShare(
  BuildContext context,
  String workspaceId, {
  String email = '',
}) async {
  final provider = sharingProjectsProvider(workspaceId);
  final project = await designSheet<ShareProject>(
    context,
    title: context.tr('individual.sharing.choose_project'),
    builder: (_) => Consumer(
      builder: (sheet, ref, _) => ref
          .watch(provider)
          .when(
            loading: _sharingLoading,
            error: (error, _) => _SharingRetry(
              error: error,
              onRetry: () => ref.invalidate(provider),
            ),
            data: (projects) => Column(
              children: [
                if (projects.isEmpty)
                  DesignLabel(sheet.tr('individual.sharing.no_projects')),
                for (final project in projects)
                  ListTile(
                    title: Text(project.name),
                    trailing: const Icon(TmsIcons.chevronNext),
                    onTap: () => Navigator.pop(sheet, project),
                  ),
              ],
            ),
          ),
    ),
  );
  if (context.mounted && project != null) {
    await showProjectAccess(context, workspaceId, project, email: email);
  }
}

Future<void> showProjectAccess(
  BuildContext context,
  String workspaceId,
  ShareProject project, {
  String email = '',
}) => designSheet<void>(
  context,
  title: context.tr('individual.sharing.project_access'),
  builder: (_) => _ProjectAccessPanel(
    accessKey: (workspaceId: workspaceId, projectId: project.id),
    email: email,
  ),
);

class _ProjectAccessPanel extends ConsumerWidget {
  const _ProjectAccessPanel({required this.accessKey, required this.email});
  final ProjectAccessKey accessKey;
  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projectSharingProvider(accessKey);
    final controller = ref.read(provider.notifier);
    return ref
        .watch(provider)
        .when(
          loading: _sharingLoading,
          error: (error, _) =>
              _SharingRetry(error: error, onRetry: controller.retry),
          data: (state) {
            final access = state.access;
            final editable = state.canManage && !state.saving;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                DesignTitle(access.project.name),
                if (!state.canManage)
                  DesignLabel(context.tr('individual.sharing.read_only')),
                _AccessLevelPicker(
                  label: context.tr('individual.sharing.link_access'),
                  level: access.linkLevel,
                  onChanged: editable
                      ? (level) => _sharingAction(
                          context,
                          () => controller.setLink(level),
                        )
                      : null,
                ),
                if (state.canManage)
                  DesignButton(
                    context.tr('individual.sharing.invite_client'),
                    onPressed: editable
                        ? () => _showInvite(context, accessKey, email)
                        : null,
                  ),
                if (access.entries.isEmpty)
                  DesignLabel(context.tr('individual.sharing.no_people')),
                for (final entry in access.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.name),
                    subtitle: Text(
                      [
                        if (entry.name != entry.email) entry.email,
                        _levelLabel(context, entry.level),
                        if (entry.pending)
                          context.tr('individual.sharing.pending'),
                      ].join(' · '),
                    ),
                    trailing: const Icon(TmsIcons.chevronNext),
                    onTap: () => _showEntry(context, accessKey, entry.id),
                  ),
              ],
            );
          },
        );
  }
}

class _AccessLevelPicker extends StatelessWidget {
  const _AccessLevelPicker({
    required this.label,
    required this.level,
    this.onChanged,
    this.allowNone = true,
  });
  final String label;
  final ShareLevel level;
  final ValueChanged<ShareLevel>? onChanged;
  final bool allowNone;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<ShareLevel>(
        isExpanded: true,
        isDense: true,
        value: level,
        items: [
          for (final value in ShareLevel.values)
            if (allowNone || value != ShareLevel.none)
              DropdownMenuItem(
                value: value,
                child: Text(_levelLabel(context, value)),
              ),
        ],
        onChanged: onChanged == null
            ? null
            : (value) {
                if (value != null && value != level) onChanged!(value);
              },
      ),
    ),
  );
}

String _levelLabel(BuildContext context, ShareLevel level) =>
    context.tr('individual.sharing.levels.${level.name}');

Widget _sharingLoading() => const Center(child: CircularProgressIndicator());

String _sharingError(BuildContext context, Object error) => switch (error) {
  SharingInputError.email => context.tr('individual.sharing.invalid_email'),
  SharingInputError.alreadyInvited => context.tr(
    'individual.sharing.already_invited',
  ),
  AccountFailure(:final type) => type.localizedMessage(context),
  _ => context.tr('network.errors.unknown'),
};

Future<void> _sharingAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
  bool close = false,
}) async {
  try {
    await action();
    if (!context.mounted) return;
    if (success != null) designToast(context, context.tr(success));
    if (close) Navigator.pop(context);
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _sharingError(context, error));
  }
}

class _SharingRetry extends StatelessWidget {
  const _SharingRetry({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      DesignLabel(_sharingError(context, error)),
      DesignButton(context.tr('workspaces.try_again'), onPressed: onRetry),
    ],
  );
}
