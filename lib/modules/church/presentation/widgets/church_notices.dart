import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../specials/presentation/widgets/special_compose.dart';
import '../../../specials/presentation/widgets/special_notices.dart';
import '../../application/church_notices.dart';
import 'church_feedback.dart';

/// Live church notices: post an announcement everyone sees, then each
/// notice with how many have read it.
class LiveChurchNotices extends ConsumerWidget {
  const LiveChurchNotices({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = churchNoticesProvider(workspaceId);
    return RefreshIndicator(
      onRefresh: () => ref
          .refresh(provider.future)
          .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      child: ref
          .watch(provider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ChurchLoadFeedback(
                  error: error,
                  retry: () => ref.invalidate(provider),
                ),
              ],
            ),
            data: (notices) => SpecialNotices(
              workspaceId: workspaceId,
              notices: notices,
              intro: 'church.live.notices_intro',
              composer: SpecialCompose(
                hint: context.tr('specials.notice_hint'),
                action: context.tr('specials.post'),
                onSend: (text) => _post(context, ref, workspaceId, text),
              ),
              onRemove: (notice) => confirmChurchRemove(
                context,
                notice.title,
                () => ref.read(provider.notifier).remove(notice),
              ),
            ),
          ),
    );
  }
}

Future<bool> _post(
  BuildContext context,
  WidgetRef ref,
  String workspaceId,
  String text,
) async {
  final ok = await runChurchAction(
    context,
    () => ref.read(churchNoticesProvider(workspaceId).notifier).post(text),
  );
  if (ok && context.mounted) {
    designToast(context, context.tr('specials.notice_posted'));
  }
  return ok;
}

/// Posts a notice from Quick add.
Future<void> showChurchNoticeSheet(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('church.live.post_church_notice'),
      builder: (_) => _NoticeForm(workspaceId: workspaceId),
    );

class _NoticeForm extends ConsumerStatefulWidget {
  const _NoticeForm({required this.workspaceId});
  final String workspaceId;
  @override
  ConsumerState<_NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends ConsumerState<_NoticeForm> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _saving = true);
    final ok = await _post(context, ref, widget.workspaceId, _text.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the notices loaded while the sheet is open.
    ref.watch(churchNoticesProvider(widget.workspaceId));
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(context.tr('church.live.notices_intro')),
        TmsTextField(
          label: context.tr('church.live.notice'),
          hideLabel: true,
          hint: context.tr('specials.notice_hint'),
          controller: _text,
          autofocus: true,
          enabled: !_saving,
          minLines: 3,
          maxLines: 6,
        ),
        TmsButton(
          label: context.tr('specials.post'),
          busy: _saving,
          onPressed: _saving ? null : _send,
        ),
      ],
    );
  }
}
