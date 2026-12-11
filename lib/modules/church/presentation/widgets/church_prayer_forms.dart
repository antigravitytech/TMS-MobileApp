import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../authentication/application/current_name.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/church_controller.dart';

/// Shares a prayer request from Quick add, for the pastors only or without
/// my name when chosen.
Future<void> showPrayerSheet(BuildContext context, ChurchController actions) =>
    designSheet<void>(
      context,
      title: context.tr('church.live.share_prayer'),
      builder: (_) => _PrayerForm(actions: actions),
    );

/// Marks [prayer] answered, with an optional testimony.
Future<void> showPrayerAnswerSheet(
  BuildContext context,
  WorkspaceRecord prayer,
  ChurchController actions,
) => designSheet<void>(
  context,
  title: context.tr('church.live.answered_title'),
  builder: (_) => _AnswerForm(prayer: prayer, actions: actions),
);

class _PrayerForm extends ConsumerStatefulWidget {
  const _PrayerForm({required this.actions});
  final ChurchController actions;
  @override
  ConsumerState<_PrayerForm> createState() => _PrayerFormState();
}

class _PrayerFormState extends ConsumerState<_PrayerForm> {
  final _text = TextEditingController();
  bool _pastors = false, _hidden = false, _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_text.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final ok = await widget.actions.sharePrayer(
      _text.text,
      ref.read(currentNameProvider).first,
      private: _pastors,
      anonymous: _hidden,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    designToast(
      context,
      context.tr(
        !ok
            ? 'workspaces.try_again'
            : _pastors
            ? 'church.sent_pastors'
            : 'church.shared',
      ),
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: DesignSpace.field,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TmsTextField(
        label: context.tr('church.live.share_prayer'),
        hideLabel: true,
        hint: context.tr('church.live.prayer_placeholder'),
        controller: _text,
        autofocus: true,
        enabled: !_saving,
        minLines: 3,
        maxLines: 6,
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          TmsChip(
            label: context.tr('church.pastors_only'),
            icon: TmsIcons.lock,
            selected: _pastors,
            onTap: () => setState(() => _pastors = !_pastors),
          ),
          TmsChip(
            label: context.tr('church.hide_name'),
            icon: TmsIcons.visibilityOff,
            selected: _hidden,
            onTap: () => setState(() => _hidden = !_hidden),
          ),
        ],
      ),
      if (_pastors) DesignLabel(context.tr('church.live.private_hint')),
      TmsButton(
        label: context.tr('church.send'),
        busy: _saving,
        onPressed: _saving ? null : _send,
      ),
    ],
  );
}

class _AnswerForm extends StatefulWidget {
  const _AnswerForm({required this.prayer, required this.actions});
  final WorkspaceRecord prayer;
  final ChurchController actions;
  @override
  State<_AnswerForm> createState() => _AnswerFormState();
}

class _AnswerFormState extends State<_AnswerForm> {
  final _testimony = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _testimony.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await widget.actions.markAnswered(
      widget.prayer,
      testimony: _testimony.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    designToast(
      context,
      context.tr(ok ? 'church.answered_toast' : 'workspaces.try_again'),
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: DesignSpace.field,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        widget.prayer.title,
        style: TextStyle(color: context.muted, height: 1.45),
      ),
      TmsTextField(
        label: context.tr('church.live.testimony'),
        hint: context.tr('church.live.testimony_hint'),
        controller: _testimony,
        enabled: !_saving,
        minLines: 3,
        maxLines: 6,
      ),
      TmsButton(
        label: context.tr('church.live.share_good_news'),
        busy: _saving,
        onPressed: _saving ? null : _save,
      ),
    ],
  );
}
