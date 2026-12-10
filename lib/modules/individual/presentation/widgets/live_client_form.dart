import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../application/clients_controller.dart';
import '../../application/individual_space.dart';

Future<void> showLiveClientForm(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: WorkspaceSection.clients.addLabel(context),
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final actions = clientsControllerProvider((workspaceId, false));
          ref.watch(actions);
          ref.watch(individualSpaceProvider(workspaceId));
          return _LiveClientForm(
            save: (record) => ref.read(actions.notifier).save(record, const []),
          );
        },
      ),
    );

class _LiveClientForm extends StatefulWidget {
  const _LiveClientForm({required this.save});

  final Future<ClientChange> Function(WorkspaceRecord) save;

  @override
  State<_LiveClientForm> createState() => _LiveClientFormState();
}

class _LiveClientFormState extends State<_LiveClientForm> {
  String name = '', role = '', stage = 'active';
  bool attempted = false, saving = false;

  Future<void> submit() async {
    if (name.trim().isEmpty) {
      setState(() => attempted = true);
      return;
    }
    setState(() => saving = true);
    final result = await widget.save(
      WorkspaceRecord(
        id: '',
        section: WorkspaceSection.clients,
        title: name.trim(),
        fields: {'role': role.trim()},
        status: clientStageStatus[stage]!,
      ),
    );
    if (!mounted) return;
    if (result == ClientChange.saved) {
      Navigator.pop(context);
      return;
    }
    setState(() => saving = false);
    designToast(context, context.tr('workspaces.try_again'));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      DesignField(
        label: context.tr('workspaces.name'),
        onChanged: (value) => setState(() => name = value),
      ),
      DesignField(
        label: context.tr('individual.client_role'),
        onChanged: (value) => role = value,
      ),
      DesignLabel(context.tr('individual.stage')),
      KitSegment<String>(
        values: clientStages,
        selected: stage,
        label: (value) => context.tr('individual.stages.$value'),
        onChanged: (value) => setState(() => stage = value),
      ),
      if (attempted && name.trim().isEmpty)
        Text(context.tr('workspaces.required_title')),
      DesignButton(
        context.tr('workspaces.save'),
        onPressed: saving ? null : submit,
      ),
    ],
  );
}
