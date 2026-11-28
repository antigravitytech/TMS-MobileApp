part of '../live_club_screen.dart';

Future<void> _showClubFeeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: WorkspaceSection.fees.addLabel(context),
      builder: (_) => _ClubFeeForm(workspaceId: workspaceId),
    );

class _ClubFeeForm extends ConsumerStatefulWidget {
  const _ClubFeeForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_ClubFeeForm> createState() => _ClubFeeFormState();
}

class _ClubFeeFormState extends ConsumerState<_ClubFeeForm> {
  final _member = TextEditingController();
  final _amount = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _member.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(ClubSpace controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await controller.addFee(_member.text, _amount.text);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = clubSpaceProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final busy = snapshot.isLoading || snapshot.value?.saving == true;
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
          controller: _member,
          enabled: !busy,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: context.tr('club.live.member_name'),
          ),
        ),
        TextField(
          controller: _amount,
          enabled: !busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: context.tr('club.live.fee_amount'),
          ),
        ),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: busy || snapshot.asData == null
              ? null
              : () => _save(ref.read(provider.notifier)),
        ),
      ],
    );
  }
}
