part of '../live_event_screen.dart';

/// A guest's edit, reply, invitation and removal.
Future<void> _showGuestSheet(
  BuildContext screen,
  String workspaceId,
  WorkspaceRecord guest,
) => designSheet<void>(
  screen,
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
          DesignButton(
            context.tr('event.live.guest_edit'),
            icon: TmsIcons.edit,
            secondary: true,
            onPressed: () {
              Navigator.pop(sheet);
              // The screen's context: this sheet's is gone once it closes.
              showEventGuestForm(screen, workspaceId, guest: guest);
            },
          ),
          const SizedBox(height: 8),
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
