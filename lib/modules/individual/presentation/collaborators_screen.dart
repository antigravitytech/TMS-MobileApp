import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../authentication/domain/account.dart';
import '../../tasks/application/individual_task_extras.dart';
import '../application/client_directory.dart';
import '../application/collaborators_controller.dart';
import '../application/project_sharing_controller.dart';
import '../domain/project_sharing.dart';
import 'widgets/invite_email_field.dart';
import 'widgets/project_sharing_sheet.dart';
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/collaborator_card.dart';
part 'widgets/collaborator_invite.dart';
part 'widgets/collaborator_sheets.dart';

/// The web's Collaborators page for an Individual workspace: everyone I
/// work with, teammates and clients, with what each can open. Share a
/// project or task, invite people, chat, assign work, change a level and
/// set what a client sees.
class CollaboratorsScreen extends ConsumerStatefulWidget {
  const CollaboratorsScreen({super.key, this.workspaceId});

  /// The Individual workspace; the active one when null.
  final String? workspaceId;

  @override
  ConsumerState<CollaboratorsScreen> createState() =>
      _CollaboratorsScreenState();
}

class _CollaboratorsScreenState extends ConsumerState<CollaboratorsScreen> {
  var _filter = CollaboratorFilter.all;
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final id = widget.workspaceId ?? ref.watch(activeWorkspaceIdProvider) ?? '';
    final provider = collaboratorsProvider(id);
    final people = ref.watch(provider);
    final list = people.value ?? const <Collaborator>[];
    final shown = filterCollaborators(list, _filter, _query);
    return DesignPage(
      title: context.tr('individual.collaborators.title'),
      children: [
        _Hero(
          counts: {
            for (final f in CollaboratorFilter.values)
              f: list.where(f.matches).length,
          },
          filter: _filter,
          onFilter: (f) => setState(() => _filter = f),
          onShare: () => _pickShare(context, id),
          onInvite: () => _openInvite(context, id),
        ),
        ...switch (people) {
          AsyncValue(value: final _?) when list.isEmpty => [
            for (final role in CollaboratorRole.values)
              _RoleCard(
                role: role,
                onTap: () => _openInvite(context, id, role: role),
              ),
          ],
          AsyncValue(hasValue: true) => [
            _SearchField(onChanged: (q) => setState(() => _query = q)),
            TmsChipRow(
              padding: 0,
              children: [
                for (final f in CollaboratorFilter.values)
                  TmsChip(
                    label: context.tr(
                      'individual.collaborators.filter.${f.name}',
                    ),
                    count: list.where(f.matches).length,
                    selected: _filter == f,
                    onTap: () => setState(() => _filter = f),
                  ),
              ],
            ),
            for (final person in shown)
              _CollaboratorCard(
                key: ValueKey(person.email),
                workspaceId: id,
                person: person,
              ),
            if (shown.isEmpty)
              DesignEmpty(
                context.tr('individual.collaborators.no_match'),
                '',
                icon: TmsIcons.searchEmpty,
              ),
          ],
          AsyncValue(:final error?) => [
            DesignLabel(_collabError(context, error)),
            DesignButton(
              context.tr('workspaces.try_again'),
              onPressed: () => ref.invalidate(provider),
            ),
          ],
          _ => [
            const Padding(
              padding: EdgeInsets.all(DesignSpace.section),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        },
      ],
    );
  }
}

String _collabError(BuildContext context, Object error) => switch (error) {
  CollaboratorInviteError.noEmail => context.tr(
    'individual.collaborators.add_email',
  ),
  CollaboratorInviteError.noProject => context.tr(
    'individual.collaborators.invite.need_project',
  ),
  SharingInputError.email => context.tr('individual.sharing.invalid_email'),
  ClientMessageUnavailable.self => context.tr(
    'individual.sharing.message_self',
  ),
  AccountFailure(:final type) => type.localizedMessage(context),
  _ => context.tr('network.errors.unknown'),
};

/// Runs a change and toasts what went wrong, or [success] when given.
Future<bool> _collabAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) designToast(context, success);
    return true;
  } on Exception catch (error) {
    if (context.mounted) designToast(context, _collabError(context, error));
    return false;
  }
}

/// The page header: what it's for, Share and Invite, and four counts that
/// also filter the list.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.counts,
    required this.filter,
    required this.onFilter,
    required this.onShare,
    required this.onInvite,
  });
  final Map<CollaboratorFilter, int> counts;
  final CollaboratorFilter filter;
  final ValueChanged<CollaboratorFilter> onFilter;
  final VoidCallback onShare, onInvite;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: context.outline),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          DesignColor.purple.withValues(alpha: .22),
          context.panel,
          DesignColor.green.withValues(alpha: .10),
        ],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: DesignSpace.item,
      children: [
        TmsChip(
          label: context.tr('individual.collaborators.kicker'),
          icon: TmsIcons.handshake,
          compact: true,
          selected: true,
        ),
        Text(
          context.tr('individual.collaborators.subtitle'),
          style: TextStyle(fontSize: 13.5, color: context.muted),
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: DesignButton(
                context.tr('individual.collaborators.share'),
                icon: TmsIcons.share,
                secondary: true,
                onPressed: onShare,
              ),
            ),
            Expanded(
              child: DesignButton(
                context.tr('individual.collaborators.invite_people'),
                icon: TmsIcons.personAdd,
                onPressed: onInvite,
              ),
            ),
          ],
        ),
        for (final row in [
          CollaboratorFilter.values.take(2),
          CollaboratorFilter.values.skip(2),
        ])
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final f in row)
                  Expanded(
                    child: _StatTile(
                      count: counts[f] ?? 0,
                      label: context.tr(
                        'individual.collaborators.stats.${f.name}',
                      ),
                      selected: filter == f,
                      onTap: () => onFilter(f),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.count,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final int count;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: context.background.withValues(alpha: .5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? DesignColor.purple : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                NumberFormat.decimalPattern(
                  context.locale.toString(),
                ).format(count),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged, this.hint});
  final ValueChanged<String> onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint ?? context.tr('individual.collaborators.search'),
        prefixIcon: const Icon(TmsIcons.search, size: 20),
        filled: true,
        fillColor: context.panel,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: border(context.outline),
        enabledBorder: border(context.outline),
        focusedBorder: border(DesignColor.purple),
      ),
    );
  }
}
