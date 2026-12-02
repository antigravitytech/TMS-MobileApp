part of '../notifications_screen.dart';

typedef _NotificationAppearance = (IconData, Color);

const _reviewAppearance = (TmsIcons.check, DesignColor.amber);
const _mentionAppearance = (TmsIcons.mention, DesignColor.purple);
const _birthdayAppearance = (TmsIcons.add, DesignColor.rose);

_NotificationAppearance _liveAppearance(String kind) => switch (kind) {
  'task_submitted' || 'task_returned' || 'task_approved' => _reviewAppearance,
  'task_mention' || 'chat_mention' => _mentionAppearance,
  'birthday_today' => _birthdayAppearance,
  'task_comment' ||
  'chat_message' ||
  'chat_request' ||
  'chat_request_accepted' => (TmsIcons.chat, DesignColor.teal),
  'guest_arrived' || 'guest_hold_over' => (TmsIcons.location, DesignColor.teal),
  'task_due_date_changed' ||
  'routine_due' ||
  'attendance_late_limit' => (TmsIcons.clock, DesignColor.amber),
  'invite_accepted' ||
  'invite_requested' => (TmsIcons.addPerson, DesignColor.blue),
  'task_access_request' ||
  'task_access_granted' => (TmsIcons.lock, DesignColor.blue),
  'task_assigned' => (TmsIcons.checkSquare, DesignColor.green),
  'routine_log_submitted' ||
  'routine_log_reviewed' ||
  'daily_digest' => (TmsIcons.report, DesignColor.blue),
  _ => (TmsIcons.notifications, DesignColor.purple),
};

String _actorInitials(String name) => name
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part.characters.first.toUpperCase())
    .join();

Color _actorColor(String actor) {
  const palette = [
    Color(0xff86d6cb),
    Color(0xffeeabb0),
    Color(0xffbcd995),
    DesignColor.amber,
    DesignColor.blue,
    Color(0xffd5cdfa),
  ];
  var index = 0;
  for (final unit in actor.toLowerCase().codeUnits) {
    index = (index * 31 + unit) % palette.length;
  }
  return palette[index];
}

class _NotificationAvatar extends StatelessWidget {
  const _NotificationAvatar({
    required this.initials,
    required this.color,
    required this.photo,
    required this.appearance,
  });

  final String initials;
  final Color color;
  final String? photo;
  final _NotificationAppearance appearance;

  @override
  Widget build(BuildContext context) {
    final (icon, badge) = appearance;
    final uri = Uri.tryParse(photo ?? '');
    final image = uri != null && uri.host.isNotEmpty && uri.scheme == 'https'
        ? NetworkImage(uri.toString())
        : null;
    final hasActor = initials.isNotEmpty || image != null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: 18,
          foregroundColor: DesignColor.ink,
          backgroundColor: hasActor ? color : badge,
          foregroundImage: image,
          onForegroundImageError: image == null ? null : (_, _) {},
          child: initials.isEmpty
              ? Icon(icon, size: 17)
              : Text(
                  initials,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
        ),
        PositionedDirectional(
          end: -4,
          bottom: -4,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: badge,
              border: Border.all(color: context.background, width: 2),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, color: DesignColor.ink, size: 11),
          ),
        ),
      ],
    );
  }
}
