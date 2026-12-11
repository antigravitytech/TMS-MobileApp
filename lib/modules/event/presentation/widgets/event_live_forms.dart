part of '../live_event_screen.dart';

/// A guest's reply, invitation and removal.
Future<void> _showGuestSheet(
  BuildContext context,
  String workspaceId,
  WorkspaceRecord guest,
) => designSheet<void>(
  context,
  title: guest.title,
  builder: (sheet) => Consumer(
    builder: (context, ref, _) {
      final space = ref.read(eventSpaceProvider(workspaceId).notifier);
      Future<void> run(Future<void> Function() step) async {
        try {
          await step();
          if (sheet.mounted) Navigator.pop(sheet);
        } on Exception catch (error) {
          if (context.mounted) {
            designToast(context, _eventError(context, error));
          }
        }
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          DesignLabel(context.tr('event.live.set_reply')),
          for (final (rsvp, label) in [
            ('attending', 'event.rsvp.confirmed'),
            ('maybe', 'event.rsvp.maybe'),
            ('declined', 'event.rsvp.declined'),
            ('invited', 'event.rsvp.pending'),
          ])
            DesignButton(
              context.tr(label),
              secondary: true,
              onPressed: () => run(() => space.setRsvp(guest, rsvp)),
            ),
          if (guest.status == WorkspaceStatus.notInvited)
            DesignButton(
              context.tr('event.live.mark_invited'),
              onPressed: () => run(() => space.invite(guest)),
            ),
          TextButton(
            onPressed: () => run(() => space.removeGuest(guest)),
            child: Text(context.tr('workspaces.remove')),
          ),
        ],
      );
    },
  ),
);
