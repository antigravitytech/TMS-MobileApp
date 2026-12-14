part of 'club_add_sheet.dart';

/// The web's "Add member" dialog for attendance: the name, their position
/// and the session they're down for.
class _ClubAttendanceForm extends ConsumerStatefulWidget {
  const _ClubAttendanceForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_ClubAttendanceForm> createState() =>
      _ClubAttendanceFormState();
}

class _ClubAttendanceFormState extends ConsumerState<_ClubAttendanceForm> {
  final _name = TextEditingController();
  final _role = TextEditingController();
  final _group = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _group.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(clubSpaceProvider(widget.workspaceId).notifier)
          .addAttendee(_name.text, role: _role.text, group: _group.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('club.form.attendee_added'));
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
    final saving = space.value?.saving == true;
    final ready = space.hasValue && !saving && !space.isLoading;
    String label(String key) => c.tr('club.form.$key');
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (space.error case final error?)
          clubLoadFeedback(c, error, () => ref.invalidate(provider)),
        TmsTextField(
          label: label('name'),
          hint: label('name_hint'),
          controller: _name,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: _error == ClubAttendanceInputError.name
              ? clubError(c, ClubAttendanceInputError.name)
              : null,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: DesignSpace.item,
          children: [
            Expanded(
              child: TmsTextField(
                label: label('position'),
                hint: label('position_hint'),
                controller: _role,
                enabled: ready,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
              ),
            ),
            Expanded(
              child: TmsTextField(
                label: label('session'),
                hint: label('session_hint'),
                controller: _group,
                enabled: ready,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          ],
        ),
        if (_error case final error?
            when error != ClubAttendanceInputError.name)
          _formError(c, error),
        TmsButton(
          label: label('attendee_save'),
          busy: saving,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}
