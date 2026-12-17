import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_member_picker.dart';
import '../../application/project_members_controller.dart';
import '../../domain/project_members.dart';
import 'project_people_fields.dart';
import 'project_ui.dart';

/// Adds people from the workspace, or invites others by email.
Future<void> showAddPeople(BuildContext context, String projectId) =>
    showProjectSheet<void>(
      context,
      builder: (_) => _AddPeople(context, projectId),
    );

class _AddPeople extends ConsumerStatefulWidget {
  const _AddPeople(this.page, this.projectId);
  final BuildContext page;
  final String projectId;

  @override
  ConsumerState<_AddPeople> createState() => _AddPeopleState();
}

class _AddPeopleState extends ConsumerState<_AddPeople> {
  var _outside = false;
  var _picked = <String>{};
  var _role = 'member';
  final _title = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _finish(String text) {
    Navigator.pop(context);
    if (widget.page.mounted) designToast(widget.page, text);
  }

  Future<void> _add(String Function(String id) nameOf) async {
    if (_busy || _picked.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final all = _picked.length;
    try {
      final failed = await ref
          .read(projectTeamProvider(widget.projectId))
          .add(_picked.toList(), role: _role, title: _title.text.trim());
      if (!mounted) return;
      if (failed.isEmpty) {
        return _finish(context.plural('project.people.added', all));
      }
      setState(() {
        // The ones that joined are done; the rest stay to try again.
        _picked = {for (final f in failed) f.who};
        _error = [
          for (final f in failed)
            '${nameOf(f.who)}: ${projectErrorText(context, f.error)}',
        ].join('\n');
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = projectErrorText(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, String>> _invite(List<String> emails, String role) async {
    try {
      final failed = await ref
          .read(projectTeamProvider(widget.projectId))
          .invite(emails, role);
      if (!mounted) return const {};
      final left = {
        for (final f in failed) f.who: projectErrorText(context, f.error),
      };
      final sent = emails.where((e) => !left.containsKey(e)).join(', ');
      if (sent.isNotEmpty) {
        final text = context.tr(
          'project.people.invite_sent',
          namedArgs: {'email': sent},
        );
        left.isEmpty ? _finish(text) : designToast(context, text);
      }
      return left;
    } on Object catch (error) {
      if (!mounted) return const {};
      final why = projectErrorText(context, error);
      return {for (final e in emails) e: why};
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(projectDetailProvider(widget.projectId)).value;
    if (p == null) return const SizedBox(height: 200);
    final people = ref.watch(projectPeopleProvider);
    final on = {for (final m in p.info.members) m.userId};
    final free = [
      for (final c in people.value ?? const <ProjectCandidate>[])
        if (!on.contains(c.id)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        Text(
          context.tr('project.people.add'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        KitSegment<bool>(
          values: const [false, true],
          selected: _outside,
          label: (outside) => context.tr(
            outside ? 'project.people.outside' : 'project.people.inside',
          ),
          onChanged: (v) => setState(() => _outside = v),
        ),
        DesignLabel(
          context.tr(
            _outside
                ? 'project.people.outside_hint'
                : 'project.people.inside_hint',
          ),
        ),
        if (_outside)
          InviteByEmail(mode: p.plan.mode, onInvite: _invite)
        else ...[
          if (people.hasError)
            ProjectNote(
              projectErrorText(context, people.error!),
              color: DesignColor.red,
              actions: [
                KitMiniButton(
                  context.tr('workspaces.try_again'),
                  onPressed: () => ref.invalidate(projectPeopleProvider),
                ),
              ],
            ),
          TmsMemberPicker(
            title: context.tr('project.people.add'),
            people: free,
            selected: _picked,
            meId: p.me,
            enabled: !_busy && !people.isLoading,
            onChanged: (ids) => setState(() => _picked = ids),
          ),
          TmsDropdownField<String>(
            label: context.tr('project.people.role'),
            value: _role,
            options: projectRolesFor(p.plan.mode),
            format: (r) => roleName(context, r),
            onChanged: (r) => setState(() => _role = r),
          ),
          TmsTextField(
            label: context.tr('project.people.title_optional'),
            hint: context.tr('project.people.title_ph'),
            controller: _title,
            maxLength: 80,
          ),
          if (_error case final error?)
            Text(error, style: const TextStyle(color: DesignColor.red)),
          DesignButton(
            _picked.isEmpty
                ? context.tr('project.people.add')
                : context.plural('project.people.add_n', _picked.length),
            icon: TmsIcons.addPerson,
            busy: _busy,
            onPressed: _picked.isEmpty
                ? null
                : () => _add(
                    (id) =>
                        free.where((c) => c.id == id).firstOrNull?.name ?? id,
                  ),
          ),
        ],
      ],
    );
  }
}
