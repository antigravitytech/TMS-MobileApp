import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

const clientStages = ['active', 'lead', 'past', 'invited'];
const proposalStages = ['todo', 'sent', 'accepted'];

const clientStageStatus = {
  'active': WorkspaceStatus.confirmed,
  'lead': WorkspaceStatus.maybe,
  'past': WorkspaceStatus.declined,
  'invited': WorkspaceStatus.pending,
};

extension ClientStage on WorkspaceRecord {
  String get stage {
    final saved = fields['stage'];
    if (section == WorkspaceSection.proposals) {
      if (proposalStages.contains(saved)) return saved!;
      return switch (status) {
        WorkspaceStatus.done => 'accepted',
        WorkspaceStatus.inProgress => 'sent',
        _ => 'todo',
      };
    }
    if (clientStages.contains(saved)) return saved!;
    return switch (status) {
      WorkspaceStatus.maybe => 'lead',
      WorkspaceStatus.done || WorkspaceStatus.declined => 'past',
      WorkspaceStatus.pending when saved != null => 'invited',
      _ => 'active',
    };
  }
}
