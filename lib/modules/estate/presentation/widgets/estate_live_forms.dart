part of '../live_estate_screen.dart';

Future<void> _showLevyForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('estate.live.add_levy'),
      builder: (_) => _EstateLevyForm(workspaceId: workspaceId),
    );

Future<void> _showIssueForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.report_issue'),
      builder: (_) => _EstateIssueForm(workspaceId: workspaceId),
    );

Future<void> _showNoticeForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('workspace_quick_add.post_notice'),
      builder: (sheet) => _EstateNoticeComposer(
        workspaceId: workspaceId,
        onPosted: () {
          if (ModalRoute.isCurrentOf(sheet) == true) Navigator.pop(sheet);
        },
      ),
    );

/// The residents picker shared by the levy and issue forms.
class _EstatePeople extends ConsumerWidget {
  const _EstatePeople({
    required this.workspaceId,
    required this.title,
    required this.selected,
    required this.onChanged,
    required this.enabled,
    this.multiple = true,
  });

  final String workspaceId, title;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool enabled, multiple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = estateMembersProvider(workspaceId);
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => _estateLoadFeedback(
            context,
            error,
            () => ref.invalidate(provider),
          ),
          data: (people) => TmsMemberPicker(
            title: title,
            people: people,
            selected: selected,
            multiple: multiple,
            meId: ref.watch(accountSessionProvider.select((a) => a?.id)),
            onInvite: ref.watch(canManageWorkspaceProvider)
                ? () => showInviteSheet(context)
                : null,
            enabled: enabled,
            onChanged: onChanged,
          ),
        );
  }
}

/// A due date that can be picked or cleared.
class _EstateDue extends StatelessWidget {
  const _EstateDue({required this.due, required this.onChanged});

  final DateTime? due;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: due ?? today.add(const Duration(days: 7)),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 3),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null) onChanged(day);
  }

  @override
  Widget build(BuildContext c) {
    final due = this.due;
    return TmsFormSection(
      label: c.tr('estate.live.due'),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: TmsPickerBox(
              icon: TmsIcons.calendar,
              text: due == null
                  ? c.tr('estate.live.no_due')
                  : DateFormat.yMMMd(c.locale.toString()).format(due),
              onTap: () => _pick(c),
            ),
          ),
          if (due != null)
            IconButton(
              tooltip: c.tr('estate.live.clear_due'),
              icon: const Icon(TmsIcons.close, size: 16),
              onPressed: () => onChanged(null),
            ),
        ],
      ),
    );
  }
}

/// Shared save handling: a form error, or the sheet closes with a toast.
mixin _EstateSave<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Object? error;

  Future<void> save(Future<void> Function() action, String done) async {
    FocusScope.of(context).unfocus();
    setState(() => error = null);
    try {
      await action();
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr(done));
        Navigator.pop(context);
      }
    } on Exception catch (failure) {
      if (mounted) setState(() => error = failure);
    }
  }

  String? fieldError(EstateInputError field) =>
      error == field ? _estateError(context, field) : null;

  /// Errors that don't belong to a field, such as a failed request.
  Widget? formError(Set<EstateInputError> fields) => switch (error) {
    final Object failure when !fields.contains(failure) => Semantics(
      liveRegion: true,
      child: DesignLabel(_estateError(context, failure)),
    ),
    _ => null,
  };
}

/// Posts an estate notice; shown on the Notices tab and from Quick add.
class _EstateNoticeComposer extends ConsumerStatefulWidget {
  const _EstateNoticeComposer({required this.workspaceId, this.onPosted});

  final String workspaceId;
  final VoidCallback? onPosted;

  @override
  ConsumerState<_EstateNoticeComposer> createState() =>
      _EstateNoticeComposerState();
}

class _EstateNoticeComposerState extends ConsumerState<_EstateNoticeComposer> {
  Object? _error;

  Future<bool> _post(String text) async {
    setState(() => _error = null);
    try {
      await ref
          .read(estateSpaceProvider(widget.workspaceId).notifier)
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
    final provider = estateSpaceProvider(widget.workspaceId);
    final snapshot = ref.watch(provider);
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.error case final error?)
          _estateLoadFeedback(context, error, () => ref.invalidate(provider)),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(_estateError(context, error)),
          ),
        SpecialCompose(
          hint: context.tr('specials.notice_hint'),
          action: context.tr('specials.post'),
          enabled:
              !snapshot.isLoading && snapshot.asData?.value.saving == false,
          onSend: _post,
        ),
      ],
    );
  }
}
