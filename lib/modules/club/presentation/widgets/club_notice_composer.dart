part of 'club_add_sheet.dart';

/// Posts a club notice; shown on the Notices tab and from Quick add.
class ClubNoticeComposer extends ConsumerStatefulWidget {
  const ClubNoticeComposer({
    super.key,
    required this.workspaceId,
    this.onPosted,
  });

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<ClubNoticeComposer> createState() => _ClubNoticeComposerState();
}

class _ClubNoticeComposerState extends ConsumerState<ClubNoticeComposer> {
  Object? _error;

  Future<bool> _post(String text) async {
    setState(() => _error = null);
    try {
      await ref
          .read(clubSpaceProvider(widget.workspaceId).notifier)
          .postNotice(text);
      if (mounted) {
        designToast(context, context.tr('specials.notice_posted'));
        widget.onPosted?.call();
      }
      return true;
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = clubSpaceProvider(widget.workspaceId);
    final space = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (space.error case final error?)
          clubLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?) _formError(context, error),
        SpecialCompose(
          hint: context.tr('specials.notice_hint'),
          action: context.tr('specials.post'),
          enabled: !space.isLoading && space.value?.saving == false,
          onSend: _post,
        ),
      ],
    );
  }
}
