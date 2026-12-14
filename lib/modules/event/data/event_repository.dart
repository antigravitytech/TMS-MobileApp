import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_calls_repository.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/event_programme_item.dart';
import 'live_event_repository.dart';

/// The planner's event and guests: projected records for the screens and
/// the raw event for the details form.
typedef EventSnapshot = ({LocalWorkspace workspace, DashboardJson event});
typedef EventVendorSnapshot = ({
  LocalWorkspace workspace,
  Map<String, List<DashboardJson>> payments,
});

/// Guest RSVP values the API accepts.
const eventRsvpValues = [
  'not_sent',
  'invited',
  'attending',
  'maybe',
  'declined',
];

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => LiveEventRepository(
    ref.watch(networkCallsRepositoryProvider),
    ref.watch(activeLiveWorkspaceProvider),
  ),
);

/// The Event planner API (`/event/*`): details, guest import and RSVP.
abstract interface class EventRepository {
  Future<EventSnapshot> load(String workspaceId);

  /// Sends a subset of event fields to `update-event`.
  Future<EventSnapshot> updateEvent(
    String workspaceId,
    Map<String, Object?> fields,
  );

  /// Imports "name, phone-or-email, seats" lines into [group].
  Future<EventSnapshot> importGuests(
    String workspaceId,
    String text, {
    String? group,
  });

  /// Adds a guest, or edits one when [guest] has an `id` (`save-guest`).
  Future<EventSnapshot> saveGuest(
    String workspaceId,
    Map<String, Object?> guest,
  );

  /// Runs a `guest-action` (`invite`, `delete`, `set_rsvp`…) on [guestIds].
  Future<EventSnapshot> guestAction(
    String workspaceId,
    String action,
    List<String> guestIds, [
    Map<String, Object?> extra = const {},
  ]);

  Future<EventVendorSnapshot> loadVendors(String workspaceId);
  Future<EventVendorSnapshot> saveVendor(
    String workspaceId,
    Map<String, Object?> fields,
  );
  Future<EventVendorSnapshot> vendorAction(
    String workspaceId,
    String id,
    String action, [
    Map<String, Object?> extra = const {},
  ]);

  Future<List<EventProgrammeItem>> loadProgramme(String workspaceId);
  Future<List<EventProgrammeItem>> saveProgrammeItem(
    String workspaceId,
    Map<String, Object?> fields,
  );
  Future<List<EventProgrammeItem>> programmeAction(
    String workspaceId,
    Map<String, Object?> fields,
  );
}
