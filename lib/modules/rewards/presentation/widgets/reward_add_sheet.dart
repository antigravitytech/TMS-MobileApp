import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../application/rewards_controller.dart';

/// "Add a reward": a name and what it costs in points.
Future<void> showRewardAdd(BuildContext context, RewardsController actions) =>
    designSheet<void>(
      context,
      title: context.tr('rewards.add'),
      builder: (_) => _RewardAddForm(actions: actions),
    );

class _RewardAddForm extends StatefulWidget {
  const _RewardAddForm({required this.actions});
  final RewardsController actions;
  @override
  State<_RewardAddForm> createState() => _RewardAddFormState();
}

class _RewardAddFormState extends State<_RewardAddForm> {
  final _name = TextEditingController();
  final _cost = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cost = int.tryParse(_cost.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (_name.text.trim().isEmpty || cost <= 0) {
      return designToast(context, context.tr('rewards.need_name_cost'));
    }
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final added = context.tr('rewards.added', namedArgs: {'name': _name.text});
    final failed = context.tr('workspaces.try_again');
    final ok = await widget.actions.addReward(_name.text, cost);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop();
    designToast(context, ok ? added : failed);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      DesignField(
        label: context.tr('rewards.name'),
        controller: _name,
        autofocus: true,
      ),
      DesignField(
        label: context.tr('rewards.cost'),
        controller: _cost,
        keyboardType: TextInputType.number,
      ),
      DesignButton(context.tr('rewards.add'), onPressed: _busy ? null : _save),
    ],
  );
}
