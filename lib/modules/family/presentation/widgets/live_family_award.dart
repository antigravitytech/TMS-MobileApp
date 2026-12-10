import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/family_home_actions.dart';
import 'family_home_input.dart';

Future<void> showFamilyHomeAward(
  BuildContext context,
  AccountWorkspace workspace,
  List<WorkspaceRecord> people,
) => designSheet<void>(
  context,
  title: context.tr('family_home.give_points'),
  builder: (_) => _AwardForm(workspace: workspace, people: people),
);

class _AwardForm extends ConsumerStatefulWidget {
  const _AwardForm({required this.workspace, required this.people});
  final AccountWorkspace workspace;
  final List<WorkspaceRecord> people;

  @override
  ConsumerState<_AwardForm> createState() => _AwardFormState();
}

class _AwardFormState extends ConsumerState<_AwardForm> {
  final _amount = TextEditingController();
  String? _person;
  Object? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final person = _person;
    if (person == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await ref
          .read(familyHomeActionsProvider(widget.workspace).notifier)
          .award(person, _amount.text);
      if (!mounted) return;
      designToast(context, context.tr('family_home.points_given'));
      Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(familyHomeActionsProvider(widget.workspace));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        FamilyPersonField(
          people: widget.people,
          selected: _person,
          onChanged: busy ? null : (id) => setState(() => _person = id),
        ),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          enabled: !busy,
          decoration: InputDecoration(labelText: context.tr('family.points')),
        ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(familyHomeError(context, error)),
          ),
        DesignButton(
          context.tr('family_home.give_points'),
          onPressed: _person == null || busy ? null : _save,
        ),
      ],
    );
  }
}
