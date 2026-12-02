enum NotificationFilter {
  all,
  mentions,
  reviews,
  unread;

  bool get unreadOnly => this == unread;

  String? get category => switch (this) {
    mentions || reviews => name,
    _ => null,
  };
}
