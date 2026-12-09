part of '../live_alumni_dues_screen.dart';

Future<void> _showAlumniNoticeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.post_notice'),
      builder: (sheet) => _AlumniNoticeComposer(
        workspaceId: workspaceId,
        onPosted: () {
          if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
        },
      ),
    );

/// Posts a class notice; shown on the Notices tab and from Quick add.
class _AlumniNoticeComposer extends ConsumerStatefulWidget {
  const _AlumniNoticeComposer({required this.workspaceId, this.onPosted});

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<_AlumniNoticeComposer> createState() =>
      _AlumniNoticeComposerState();
}

class _AlumniNoticeComposerState extends ConsumerState<_AlumniNoticeComposer> {
  Object? _error;

  Future<bool> _post(AlumniDuesController controller, String text) async {
    setState(() => _error = null);
    try {
      await controller.postNotice(text);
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
    final provider = alumniDuesProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _duesLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_duesError(context, error)),
          ),
        SpecialCompose(
          hint: context.tr('specials.notice_hint'),
          action: context.tr('specials.post'),
          enabled:
              !snapshot.isLoading && snapshot.asData?.value.saving == false,
          onSend: (text) => _post(ref.read(provider.notifier), text),
        ),
      ],
    );
  }
}
