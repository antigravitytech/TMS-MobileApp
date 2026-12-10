import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../application/family_quick_add.dart';

String familyHomeError(BuildContext context, Object error) => switch (error) {
  FamilyQuickInputError() => context.tr('family_home.input_${error.name}'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};

class FamilyPersonField extends StatelessWidget {
  const FamilyPersonField({
    super.key,
    required this.people,
    required this.selected,
    required this.onChanged,
    this.optional = false,
  });

  final List<WorkspaceRecord> people;
  final String? selected;
  final ValueChanged<String?>? onChanged;
  final bool optional;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey((selected, optional)),
    isExpanded: true,
    initialValue: people.any((person) => person.id == selected)
        ? selected
        : optional
        ? ''
        : null,
    decoration: InputDecoration(labelText: context.tr('family.who')),
    items: [
      if (optional)
        DropdownMenuItem(value: '', child: Text(context.tr('family.everyone'))),
      for (final person in people)
        DropdownMenuItem(
          value: person.id,
          child: Text(person.title, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged == null
        ? null
        : (id) => onChanged!(id?.isEmpty == true ? null : id),
  );
}
