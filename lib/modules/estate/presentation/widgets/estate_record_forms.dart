part of '../live_estate_screen.dart';

/// "Add levy", as on the web: the houses or residents it's for, the levy,
/// what's already paid, a due date and a note. Each resident gets a row.
class _EstateLevyForm extends ConsumerStatefulWidget {
  const _EstateLevyForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_EstateLevyForm> createState() => _EstateLevyFormState();
}

class _EstateLevyFormState extends ConsumerState<_EstateLevyForm>
    with _EstateSave {
  final _amount = TextEditingController();
  final _paid = TextEditingController(text: '0');
  final _note = TextEditingController();
  var _residents = <String>{};
  DateTime? _due;

  @override
  void dispose() {
    _amount.dispose();
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final snapshot = ref.watch(estateSpaceProvider(widget.workspaceId));
    final people = ref.watch(estateMembersProvider(widget.workspaceId));
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final failure?)
          _estateLoadFeedback(
            c,
            failure,
            () => ref.invalidate(estateSpaceProvider(widget.workspaceId)),
          ),
        ?formError(const {
          EstateInputError.house,
          EstateInputError.amount,
          EstateInputError.paid,
        }),
        TmsFormSection(
          label: c.tr('estate.live.house'),
          helper:
              fieldError(EstateInputError.house) ??
              c.tr('estate.live.residents_pick'),
          child: _EstatePeople(
            workspaceId: widget.workspaceId,
            title: c.tr('estate.live.house'),
            selected: _residents,
            enabled: ready,
            onChanged: (ids) => setState(() => _residents = ids),
          ),
        ),
        TmsTextField(
          label: c.tr('estate.live.levy_amount'),
          controller: _amount,
          enabled: ready,
          markRequired: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          errorText: fieldError(EstateInputError.amount),
        ),
        TmsTextField(
          label: c.tr('estate.live.already_paid'),
          controller: _paid,
          enabled: ready,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          errorText: fieldError(EstateInputError.paid),
        ),
        _EstateDue(due: _due, onChanged: (day) => setState(() => _due = day)),
        TmsTextField(
          label: c.tr('estate.live.note'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(
          label: c.tr('workspaces.save'),
          busy: saving,
          onPressed: ready
              ? () => save(
                  () => ref
                      .read(estateSpaceProvider(widget.workspaceId).notifier)
                      .addLevy(
                        [
                          for (final person
                              in people.value ?? const <EstateResident>[])
                            if (_residents.contains(person.id)) person,
                        ],
                        amount: _amount.text,
                        paid: _paid.text,
                        due: _due,
                        note: _note.text,
                      ),
                  'estate.live.levy_saved',
                )
              : null,
        ),
      ],
    );
  }
}

/// "Report an issue", as on the web: what's wrong, who's fixing it, when
/// by and a note.
class _EstateIssueForm extends ConsumerStatefulWidget {
  const _EstateIssueForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_EstateIssueForm> createState() => _EstateIssueFormState();
}

class _EstateIssueFormState extends ConsumerState<_EstateIssueForm>
    with _EstateSave {
  final _title = TextEditingController();
  final _note = TextEditingController();
  String? _owner;
  DateTime? _due;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final snapshot = ref.watch(estateSpaceProvider(widget.workspaceId));
    final saving = snapshot.value?.saving == true;
    final ready = snapshot.hasValue && !saving;
    return Column(
      spacing: DesignSpace.section,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final failure?)
          _estateLoadFeedback(
            c,
            failure,
            () => ref.invalidate(estateSpaceProvider(widget.workspaceId)),
          ),
        ?formError(const {EstateInputError.issue}),
        TmsTextField(
          label: c.tr('estate.live.issue_title'),
          hint: c.tr('estate.issues.hint'),
          controller: _title,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.next,
          errorText: fieldError(EstateInputError.issue),
        ),
        TmsFormSection(
          label: c.tr('workspaces.assigned_to'),
          child: _EstatePeople(
            workspaceId: widget.workspaceId,
            title: c.tr('workspaces.assigned_to'),
            selected: {?_owner},
            multiple: false,
            enabled: ready,
            onChanged: (ids) => setState(() => _owner = ids.firstOrNull),
          ),
        ),
        _EstateDue(due: _due, onChanged: (day) => setState(() => _due = day)),
        TmsTextField(
          label: c.tr('estate.live.note'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
        ),
        TmsButton(
          label: c.tr('estate.live.report'),
          busy: saving,
          onPressed: ready
              ? () => save(
                  () => ref
                      .read(estateSpaceProvider(widget.workspaceId).notifier)
                      .addIssue(
                        _title.text,
                        owner: _owner,
                        due: _due,
                        note: _note.text,
                      ),
                  'estate.live.issue_saved',
                )
              : null,
        ),
      ],
    );
  }
}
