part of 'live_space_projection.dart';

/// People sections whose `role` (details, position) is shown as notes.
const _withRole = {
  WorkspaceSection.clients,
  WorkspaceSection.directory,
  WorkspaceSection.attendance,
};

int dashboardKobo(Object? value) {
  final match = RegExp(
    r'^(-?)(\d+)(?:\.(\d+))?$',
  ).firstMatch(value?.toString() ?? '');
  if (match == null) return 0;
  final whole = int.tryParse(match[2]!) ?? 0;
  final cents = int.parse((match[3] ?? '').padRight(2, '0').substring(0, 2));
  return (whole * 100 + cents) * (match[1] == '-' ? -1 : 1);
}

/// The live workspace as an empty local one: enough for a section screen,
/// which loads its own records.
LocalWorkspace? liveWorkspaceShell(AccountWorkspace workspace) {
  final name = workspace.kind == 'specials'
      ? workspace.subtype
      : workspace.kind;
  final kind = WorkspaceKind.values.where((k) => k.name == name).firstOrNull;
  if (kind == null) return null;
  return LocalWorkspace(
    id: workspace.id,
    kind: kind,
    name: workspace.name,
    records: const [],
  );
}
