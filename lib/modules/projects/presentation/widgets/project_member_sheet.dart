import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_response.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../authentication/domain/account.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';

/// Picks workspace members to add to a project. Each tap adds one person
/// straight away and marks them added, so several can be added in a row.
Future<void> showAddProjectMembers(BuildContext context, String projectId) =>
    designSheet<void>(
      context,
      title: context.tr('project.members.add_title'),
      builder: (_) => _AddMembers(projectId: projectId),
    );

class _AddMembers extends ConsumerStatefulWidget {
  const _AddMembers({required this.projectId});
  final String projectId;
  @override
  ConsumerState<_AddMembers> createState() => _AddMembersState();
}

class _AddMembersState extends ConsumerState<_AddMembers> {
  String _query = '';
  final _added = <String>{};
  final _busy = <String>{};

  /// Everyone who could be added when the sheet opened, so people stay in
  /// place (marked added) instead of jumping out of the list.
  List<ProjectCandidate>? _people;

  Future<void> _add(ProjectCandidate person) async {
    if (_busy.contains(person.id) || _added.contains(person.id)) return;
    setState(() => _busy.add(person.id));
    try {
      await ref
          .read(projectMembersProvider(widget.projectId).notifier)
          .add(person);
      if (mounted) setState(() => _added.add(person.id));
    } catch (error) {
      if (!mounted) return;
      designToast(
        context,
        error is AccountFailure && error.type == NetworkFailureType.conflict
            ? context.tr(
                'project.members.already',
                namedArgs: {'name': person.name},
              )
            : taskErrorMessage(context, error),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(person.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(projectMembersProvider(widget.projectId)).value;
    final people = _people ??= team?.available;
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final p in people ?? const <ProjectCandidate>[])
        if (q.isEmpty || '${p.name} ${p.detail}'.toLowerCase().contains(q)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignLabel(context.tr('project.members.add_body')),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: context.tr('project.members.search'),
            prefixIcon: const Icon(TmsIcons.search, size: 20),
            filled: true,
            fillColor: context.panel,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: context.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: context.outline),
            ),
          ),
        ),
        if (people == null)
          const LinearProgressIndicator()
        else if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: DesignLabel(
                context.tr(
                  people.isEmpty
                      ? 'project.members.everyone_added'
                      : 'project.members.no_match',
                ),
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .5,
            ),
            child: SingleChildScrollView(
              child: DesignSection(
                children: [
                  for (final p in shown)
                    _CandidateRow(
                      person: p,
                      added: _added.contains(p.id),
                      busy: _busy.contains(p.id),
                      onAdd: () => _add(p),
                    ),
                ],
              ),
            ),
          ),
        DesignButton(
          context.tr(_added.isEmpty ? 'common.cancel' : 'project.members.done'),
          secondary: _added.isEmpty,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.person,
    required this.added,
    required this.busy,
    required this.onAdd,
  });
  final ProjectCandidate person;
  final bool added, busy;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final initials = person.name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.substring(0, 1).toUpperCase())
        .join();
    return ListTile(
      onTap: added || busy ? null : onAdd,
      leading: DesignAvatar(initials, size: 38, color: const Color(0xffc9cbe0)),
      title: Text(
        person.name,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: person.detail.isEmpty ? null : DesignLabel(person.detail),
      trailing: AnimatedSwitcher(
        duration: DesignMotion.duration(context, DesignMotion.fast),
        child: busy
            ? const SizedBox.square(
                key: ValueKey('busy'),
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
            : added
            ? Row(
                key: const ValueKey('added'),
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Icon(
                    TmsIcons.checkCircle,
                    size: 18,
                    color: DesignColor.green,
                  ),
                  Text(
                    context.tr('project.members.added'),
                    style: const TextStyle(
                      color: DesignColor.green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            : Row(
                key: const ValueKey('add'),
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Icon(TmsIcons.add, size: 18, color: context.lavender),
                  Text(
                    context.tr('project.members.add_one'),
                    style: TextStyle(
                      color: context.lavender,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
