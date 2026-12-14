import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../application/event_space.dart';

/// The event planner's failures as user-facing copy.
String eventErrorMessage(BuildContext context, Object error) => switch (error) {
  EventInputError.name => context.tr('event.live.name_required'),
  EventInputError.capacity => context.tr('event.live.capacity_invalid'),
  EventInputError.budget => context.tr('event.live.budget_invalid'),
  EventInputError.time => context.tr('church.live.time_invalid'),
  EventInputError.guests => context.tr('workspaces.invalid_guest_list'),
  EventInputError.rsvp ||
  EventInputError.changed => context.tr('event.live.changed'),
  EventInputError.tableName => context.tr('event.live.table_name_required'),
  EventInputError.tableSeats => context.tr('event.live.table_seats_required'),
  EventInputError.tablePosition => context.tr(
    'event.live.table_position_invalid',
  ),
  EventInputError.tableFull => context.tr('workspaces.table_full'),
  EventInputError.tableOccupied => context.tr('event.live.table_occupied'),
  EventInputError.guestName => context.tr('event.live.guest_name_required'),
  EventInputError.guestSeats => context.tr('event.live.guest_seats_invalid'),
  EventInputError.guestEmail => context.tr('event.live.guest_email_invalid'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};
