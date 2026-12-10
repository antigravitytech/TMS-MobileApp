part of '../live_alumni_dues_screen.dart';

/// Asks before a removal, in the app's destructive dialog.
Future<bool> _confirm(BuildContext context, String message) =>
    showTmsConfirmDialog(
      context,
      title: context.tr('workspaces.remove'),
      message: message,
      confirmLabel: context.tr('workspaces.remove'),
      icon: TmsIcons.delete,
      destructive: true,
    );

Future<void> _showCommitteeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('alumni.live.new_committee'),
      builder: (_) => _AlumniCommitteeForm(workspaceId: workspaceId),
    );

Future<void> _showMembersForm(
  BuildContext context,
  String workspaceId,
  AlumniCommittee committee,
) => designSheet<void>(
  context,
  title: committee.name,
  builder: (_) =>
      _AlumniCommitteeForm(workspaceId: workspaceId, committee: committee),
);

/// A new committee (its name, lead and members, as on the web), or an
/// existing one's lead and members.
class _AlumniCommitteeForm extends ConsumerStatefulWidget {
  const _AlumniCommitteeForm({required this.workspaceId, this.committee});

  final String workspaceId;
  final AlumniCommittee? committee;

  @override
  ConsumerState<_AlumniCommitteeForm> createState() =>
      _AlumniCommitteeFormState();
}

class _AlumniCommitteeFormState extends ConsumerState<_AlumniCommitteeForm> {
  final _name = TextEditingController();
  late var _members = {...?widget.committee?.memberIds};
  late var _lead = <String>{
    if (widget.committee?.lead case final lead? when lead.isNotEmpty) lead,
  };
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final controller = ref.read(
      alumniDuesProvider(widget.workspaceId).notifier,
    );
    final lead = _lead.firstOrNull;
    try {
      if (widget.committee case final committee?) {
        await controller.setCommitteeMembers(committee, lead, [..._members]);
      } else {
        await controller.addCommittee(
          _name.text,
          lead: lead,
          members: [..._members],
        );
      }
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final people = ref.watch(alumniMembersProvider(widget.workspaceId));
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    final me = ref.watch(accountSessionProvider.select((a) => a?.id));
    final invite = ref.watch(canManageWorkspaceProvider)
        ? () => showInviteSheet(context)
        : null;
    Widget pick(Widget Function(List<AlumniMember>) builder) => people.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => _duesLoadFeedback(
        c,
        error,
        () => ref.invalidate(alumniMembersProvider(widget.workspaceId)),
      ),
      data: builder,
    );
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?
            when error != AlumniDuesInputError.committee)
          Semantics(liveRegion: true, child: DesignLabel(_duesError(c, error))),
        if (widget.committee == null)
          TmsTextField(
            label: c.tr('alumni.live.committee_name'),
            controller: _name,
            enabled: ready,
            autofocus: true,
            markRequired: true,
            errorText: _error == AlumniDuesInputError.committee
                ? _duesError(c, AlumniDuesInputError.committee)
                : null,
          ),
        TmsFormSection(
          label: c.tr('alumni.live.lead'),
          child: pick(
            (people) => TmsMemberPicker(
              title: c.tr('alumni.live.lead'),
              people: people,
              selected: _lead,
              multiple: false,
              placeholder: c.tr('alumni.pick_lead'),
              meId: me,
              onInvite: invite,
              enabled: ready,
              onChanged: (ids) => setState(() {
                _lead = ids;
                _members = {..._members, ...ids};
              }),
            ),
          ),
        ),
        TmsFormSection(
          label: c.tr('alumni.live.members'),
          child: pick(
            (people) => TmsMemberPicker(
              title: c.tr('alumni.live.members'),
              people: people,
              selected: _members,
              meId: me,
              onInvite: invite,
              enabled: ready,
              onChanged: (ids) => setState(() {
                _members = ids;
                if (!ids.containsAll(_lead)) _lead = {};
              }),
            ),
          ),
        ),
        TmsButton(
          label: c.tr('workspaces.save'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}

Future<void> _showTodoForm(
  BuildContext context,
  String workspaceId,
  AlumniCommittee committee,
) => designSheet<void>(
  context,
  title: context.tr('alumni.live.add_todo'),
  builder: (_) =>
      _AlumniTodoForm(workspaceId: workspaceId, committee: committee),
);

/// "Add a to-do" on one committee.
class _AlumniTodoForm extends ConsumerStatefulWidget {
  const _AlumniTodoForm({required this.workspaceId, required this.committee});

  final String workspaceId;
  final AlumniCommittee committee;

  @override
  ConsumerState<_AlumniTodoForm> createState() => _AlumniTodoFormState();
}

class _AlumniTodoFormState extends ConsumerState<_AlumniTodoForm> {
  final _title = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    try {
      await ref
          .read(alumniDuesProvider(widget.workspaceId).notifier)
          .addTodo(widget.committee, _title.text);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final snapshot = ref.watch(alumniDuesProvider(widget.workspaceId));
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error? when error != AlumniDuesInputError.todo)
          Semantics(liveRegion: true, child: DesignLabel(_duesError(c, error))),
        TmsTextField(
          label: c.tr('alumni.live.todo'),
          hint: c.tr('alumni.live.todo_hint'),
          controller: _title,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          errorText: _error == AlumniDuesInputError.todo
              ? _duesError(c, AlumniDuesInputError.todo)
              : null,
        ),
        TmsButton(
          label: c.tr('workspaces.save'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}
