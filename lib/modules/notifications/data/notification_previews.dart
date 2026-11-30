enum NotificationKind { review, mention, birthday }

enum NotificationDay { today, yesterday }

typedef NotificationPreview = ({
  int id,
  NotificationKind kind,
  NotificationDay day,
  String initials,
  String message,
  int? ageMinutes,
  String? taskId,
});

const notificationPreviews = <NotificationPreview>[
  (
    id: 0,
    taskId: 'TK-142',
    kind: NotificationKind.review,
    day: NotificationDay.today,
    initials: 'TB',
    message: 'tunde_resubmitted',
    ageMinutes: null,
  ),
  (
    id: 1,
    taskId: 'TK-158',
    kind: NotificationKind.review,
    day: NotificationDay.today,
    initials: 'AE',
    message: 'amaka_submitted',
    ageMinutes: null,
  ),
  (
    id: 2,
    taskId: null,
    kind: NotificationKind.birthday,
    day: NotificationDay.today,
    initials: 'MB',
    message: 'mama_bisi_birthday',
    ageMinutes: 5,
  ),
  (
    id: 3,
    taskId: null,
    kind: NotificationKind.birthday,
    day: NotificationDay.today,
    initials: 'TB',
    message: 'tunde_birthday',
    ageMinutes: 5,
  ),
  (
    id: 4,
    taskId: null,
    kind: NotificationKind.mention,
    day: NotificationDay.yesterday,
    initials: 'DM',
    message: 'david_mentioned',
    ageMinutes: 720,
  ),
  (
    id: 5,
    taskId: 'TK-133',
    kind: NotificationKind.review,
    day: NotificationDay.yesterday,
    initials: 'SJ',
    message: 'sarah_submitted',
    ageMinutes: 1140,
  ),
];
