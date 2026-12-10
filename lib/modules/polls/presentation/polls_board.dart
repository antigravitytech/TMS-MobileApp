import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart'
    show accountErrorMessage;
import '../application/polls_controller.dart';
import '../domain/poll.dart';
import 'new_poll_sheet.dart';
import 'poll_card.dart';

/// The Poll page, as on the web: every poll in the workspace, made here or
/// in a chat, with All, Needs your vote and Mine filters and a new poll.
class PollsBoard extends ConsumerStatefulWidget {
  const PollsBoard({super.key, required this.workspaceId, this.intro});

  final String workspaceId;

  /// Optional copy key for a line above the filters.
  final String? intro;

  @override
  ConsumerState<PollsBoard> createState() => _PollsBoardState();
}

class _PollsBoardState extends ConsumerState<PollsBoard> {
  PollFilter _filter = PollFilter.all;
  bool _busy = false;

  PollsController get _polls =>
      ref.read(pollsProvider(widget.workspaceId).notifier);

  String _error(Object error) => error is AccountFailure
      ? accountErrorMessage(context, error)
      : context.tr('workspaces.try_again');

  Future<bool> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) designToast(context, done);
      return true;
    } on Exception catch (error) {
      if (mounted) designToast(context, _error(error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Poll poll) async {
    final done = context.tr('polls.deleted');
    final sure = await showTmsConfirmDialog(
      context,
      title: context.tr('polls.delete'),
      message: context.tr('polls.delete_body'),
      confirmLabel: context.tr('polls.delete'),
      icon: TmsIcons.delete,
      destructive: true,
    );
    if (sure && mounted) await _run(() => _polls.delete(poll), done);
  }

  @override
  Widget build(BuildContext c) {
    final load = ref.watch(pollsProvider(widget.workspaceId));
    final polls = load.value ?? const <Poll>[];
    bool shown(Poll p, PollFilter f) => switch (f) {
      PollFilter.all => true,
      PollFilter.vote => p.needsMyVote,
      PollFilter.mine => p.owner,
    };
    final list = polls.where((p) => shown(p, _filter)).toList();
    final add = DesignButton(
      c.tr('polls.new'),
      secondary: true,
      onPressed: () => showNewPollSheet(c, widget.workspaceId),
    );
    return RefreshIndicator(
      onRefresh: _polls.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(0, 14, 0, DesignSpace.fabClearance),
        children: [
          if (widget.intro case final intro?)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: DesignLabel(c.tr(intro)),
            ),
          if (load.hasError && !load.hasValue)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: DesignSpace.item,
                children: [
                  DesignLabel(_error(load.error!)),
                  DesignButton(
                    c.tr('workspaces.try_again'),
                    secondary: true,
                    onPressed: () =>
                        ref.invalidate(pollsProvider(widget.workspaceId)),
                  ),
                ],
              ),
            )
          else if (!load.hasValue)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            TmsChipRow(
              children: [
                for (final f in PollFilter.values)
                  TmsChip(
                    label: c.tr('polls.filters.${f.name}'),
                    count: polls.where((p) => shown(p, f)).length,
                    selected: _filter == f,
                    onTap: () => setState(() => _filter = f),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: DesignSpace.item,
                children: [
                  if (list.isEmpty)
                    DesignEmpty(c.tr('polls.empty'), c.tr('polls.empty_body')),
                  for (final poll in list)
                    PollCard(
                      key: ValueKey(poll.id),
                      poll: poll,
                      busy: _busy,
                      onVote: (ids) => _run(
                        () => _polls.vote(poll, ids),
                        c.tr('polls.voted'),
                      ),
                      onClose: () => _run(
                        () => _polls.close(poll),
                        c.tr(
                          poll.closed ? 'polls.reopened' : 'polls.closed_toast',
                        ),
                      ),
                      onDelete: () => _delete(poll),
                    ),
                  add,
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
