part of '../live_club_screen.dart';

Future<void> _showClubAttendanceForm(
  BuildContext context,
  String workspaceId,
) => designSheet<void>(
  context,
  title: context.tr('club.live.attendance_add'),
  builder: (_) => _ClubAttendanceForm(workspaceId: workspaceId),
);

class _ClubAttendanceForm extends ConsumerStatefulWidget {
  const _ClubAttendanceForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_ClubAttendanceForm> createState() =>
      _ClubAttendanceFormState();
}

class _ClubAttendanceFormState extends ConsumerState<_ClubAttendanceForm> {
  final _name = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(ClubSpace controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await controller.addAttendee(_name.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = clubSpaceProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final ready = !snapshot.isLoading && snapshot.asData?.value.saving == false;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_clubError(context, error)),
          ),
        TextField(
          controller: _name,
          enabled: ready,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: context.tr('club.live.member_name'),
          ),
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: ready ? () => _save(ref.read(provider.notifier)) : null,
        ),
      ],
    );
  }
}
