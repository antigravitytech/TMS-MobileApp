part of 'live_space_projection.dart';

/// An Individual workspace's gigs, with their health, progress and next
/// milestone for Home's "Gig to watch".
void _addGigs(List<WorkspaceRecord> records, LiveHomeData data) {
  if (!data.failed.contains('projects')) {
    records.removeWhere((record) => record.section == WorkspaceSection.gigs);
    for (final row in data.rows('projects')) {
      try {
        records.add(gigFromJson(row, const []));
      } on TypeError {
        // A row without an id or name isn't a gig.
      }
    }
  }
}
