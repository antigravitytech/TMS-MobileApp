part of '../live_alumni_dues_screen.dart';

Future<void> _showPledgeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('alumni.live.add_pledge'),
      builder: (_) => _AlumniPledgeForm(workspaceId: workspaceId),
    );

/// "Add pledge", as on the web: the members it's for, the amount pledged,
/// what's already paid, a due date and a note. Each member gets a row.
class _AlumniPledgeForm extends ConsumerStatefulWidget {
  const _AlumniPledgeForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_AlumniPledgeForm> createState() => _AlumniPledgeFormState();
}

class _AlumniPledgeFormState extends ConsumerState<_AlumniPledgeForm> {
  final _amount = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _note = TextEditingController();
  var _members = <String>{};
  DateTime? _due;
  Object? _error;

  @override
  void dispose() {
    _amount.dispose();
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: _due ?? today.add(const Duration(days: 30)),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 3),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null && mounted) setState(() => _due = day);
  }

  Future<void> _save(List<AlumniMember> people) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(alumniDuesProvider(widget.workspaceId).notifier)
          .addPledge(
            [
              for (final person in people)
                if (_members.contains(person.id)) person,
            ],
            amount: _amount.text,
            paid: _paid.text,
            due: _due,
            note: _note.text,
          );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('alumni.live.pledge_saved'));
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  String? _fieldError(AlumniDuesInputError field) =>
      _error == field ? _duesError(context, field) : null;

  @override
  Widget build(BuildContext c) {
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final people = ref.watch(alumniMembersProvider(widget.workspaceId));
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    final due = _due;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(c, error, () => ref.invalidate(provider)),
        if (_error case final error?
            when error is! AlumniDuesInputError ||
                error == AlumniDuesInputError.changed)
          Semantics(liveRegion: true, child: DesignLabel(_duesError(c, error))),
        TmsFormSection(
          label: c.tr('alumni.live.pledge_members'),
          helper:
              _fieldError(AlumniDuesInputError.members) ??
              c.tr('alumni.live.members_pick'),
          child: people.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => _duesLoadFeedback(
              c,
              error,
              () => ref.invalidate(alumniMembersProvider(widget.workspaceId)),
            ),
            data: (people) => TmsMemberPicker(
              title: c.tr('alumni.live.pledge_members'),
              people: people,
              selected: _members,
              meId: ref.watch(accountSessionProvider.select((a) => a?.id)),
              onInvite: ref.watch(canManageWorkspaceProvider)
                  ? () => showInviteSheet(context)
                  : null,
              enabled: ready,
              onChanged: (ids) => setState(() => _members = ids),
            ),
          ),
        ),
        TmsTextField(
          label: c.tr('alumni.live.pledge_amount'),
          controller: _amount,
          enabled: ready,
          markRequired: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          errorText: _fieldError(AlumniDuesInputError.amount),
        ),
        TmsTextField(
          label: c.tr('alumni.live.already_paid'),
          controller: _paid,
          enabled: ready,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          errorText: _fieldError(AlumniDuesInputError.paid),
        ),
        TmsFormSection(
          label: c.tr('alumni.live.due'),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: TmsPickerBox(
                  icon: TmsIcons.calendar,
                  text: due == null
                      ? c.tr('alumni.live.no_due')
                      : DateFormat.yMMMd(c.locale.toString()).format(due),
                  onTap: _pickDue,
                ),
              ),
              if (due != null)
                IconButton(
                  tooltip: c.tr('alumni.live.clear_due'),
                  icon: const Icon(TmsIcons.close, size: 16),
                  onPressed: () => setState(() => _due = null),
                ),
            ],
          ),
        ),
        TmsTextField(
          label: c.tr('alumni.live.note'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(
          label: c.tr('workspaces.save'),
          busy: saving,
          onPressed: ready ? () => _save(people.value ?? const []) : null,
        ),
      ],
    );
  }
}
