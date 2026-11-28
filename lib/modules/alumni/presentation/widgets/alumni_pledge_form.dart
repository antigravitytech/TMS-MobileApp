part of '../live_alumni_dues_screen.dart';

Future<void> _showPledgeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: WorkspaceSection.dues.addLabel(context),
      builder: (_) => _AlumniPledgeForm(workspaceId: workspaceId),
    );

class _AlumniPledgeForm extends ConsumerStatefulWidget {
  const _AlumniPledgeForm({required this.workspaceId});

  final String workspaceId;

  @override
  ConsumerState<_AlumniPledgeForm> createState() => _AlumniPledgeFormState();
}

class _AlumniPledgeFormState extends ConsumerState<_AlumniPledgeForm> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(AlumniDuesController controller) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await controller.add(_name.text, _amount.text);
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    final ready = !snapshot.isLoading && snapshot.asData?.value.saving == false;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_duesError(context, error)),
          ),
        TextField(
          controller: _name,
          enabled: ready,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: context.tr('alumni.live.member_name'),
          ),
        ),
        TextField(
          controller: _amount,
          enabled: ready,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: context.tr('alumni.live.pledge_amount'),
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
