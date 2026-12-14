part of 'live_space_projection.dart';

/// Adds `/poll/` polls as [section] records with their vote counts.
void _addPolls(
  List<WorkspaceRecord> records,
  LiveHomeData data, {
  bool newestLast = false,
  WorkspaceSection section = WorkspaceSection.poll,
}) {
  final polls = data.rows('polls');
  for (final poll in newestLast ? polls.reversed : polls) {
    final title = dashboardText(poll['question']);
    if (poll['id'] is! String || title.isEmpty) continue;
    final options = dashboardRows(poll['options']);
    records.add(
      WorkspaceRecord(
        id: poll['id'] as String,
        section: section,
        title: title,
        options: options
            .map((option) => dashboardText(option['label']))
            .where((label) => label.isNotEmpty)
            .toList(),
        fields: {
          for (final (index, option) in options.indexed)
            'votes$index': '${dashboardInteger(option['votes'])}',
        },
      ),
    );
  }
}
