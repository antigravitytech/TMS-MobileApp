part of 'club_add_sheet.dart';

/// The web's "Add member fee" dialog: members picked from the club, the
/// fee, what is already paid, a due date and a note. Each member gets
/// their own fee row.
class _ClubFeeForm extends ConsumerStatefulWidget {
  const _ClubFeeForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_ClubFeeForm> createState() => _ClubFeeFormState();
}

class _ClubFeeFormState extends ConsumerState<_ClubFeeForm> {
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

  Future<void> _save(List<TmsMember> people) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final picked = [
      for (final person in people)
        if (_members.contains(person.id)) person,
    ];
    try {
      await ref
          .read(clubSpaceProvider(widget.workspaceId).notifier)
          .addFee(
            picked,
            amount: _amount.text,
            paid: _paid.text,
            due: _due,
            note: _note.text,
          );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(
          context,
          context.plural('club.form.fees_added', picked.length),
        );
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final provider = clubSpaceProvider(widget.workspaceId);
    final space = ref.watch(provider);
    final members = clubMembersProvider(widget.workspaceId);
    final people = ref.watch(members);
    final saving = space.value?.saving == true;
    final ready = space.hasValue && !saving && !space.isLoading;
    String label(String key) => c.tr('club.form.$key');
    String? fieldError(ClubFeeInputError field) =>
        _error == field ? clubError(c, field) : null;
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (space.error case final error?)
          clubLoadFeedback(c, error, () => ref.invalidate(provider)),
        TmsFormSection(
          label: label('members'),
          helper:
              fieldError(ClubFeeInputError.member) ?? label('members_helper'),
          child: people.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) =>
                clubLoadFeedback(c, error, () => ref.invalidate(members)),
            data: (people) => TmsMemberPicker(
              title: label('members'),
              people: people,
              selected: _members,
              meId: ref.watch(accountSessionProvider.select((a) => a?.id)),
              onInvite: ref.watch(canManageWorkspaceProvider)
                  ? () => showInviteSheet(c)
                  : null,
              enabled: ready,
              onChanged: (ids) => setState(() => _members = ids),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: DesignSpace.item,
          children: [
            Expanded(
              child: TmsTextField(
                label: label('amount'),
                controller: _amount,
                enabled: ready,
                markRequired: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                errorText: fieldError(ClubFeeInputError.amount),
              ),
            ),
            Expanded(
              child: TmsTextField(
                label: label('paid'),
                controller: _paid,
                enabled: ready,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                errorText: fieldError(ClubFeeInputError.paid),
              ),
            ),
          ],
        ),
        TmsFormSection(
          label: label('due'),
          child: TmsDateBox(
            value: _due,
            empty: label('no_due'),
            enabled: ready,
            onPicked: (day) => setState(() => _due = day),
            onClear: _due == null ? null : () => setState(() => _due = null),
          ),
        ),
        TmsTextField(
          label: label('note'),
          hint: label('note_hint'),
          controller: _note,
          enabled: ready,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (_error case final error?
            when error is! ClubFeeInputError ||
                error == ClubFeeInputError.balanceChanged)
          _formError(c, error),
        TmsButton(
          label: label('fee_save'),
          busy: saving,
          onPressed: ready && people.hasValue
              ? () => _save(people.requireValue)
              : null,
        ),
      ],
    );
  }
}
