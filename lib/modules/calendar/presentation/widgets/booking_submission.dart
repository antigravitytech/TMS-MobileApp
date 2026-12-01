part of 'book_meeting_sheet.dart';

extension _BookingSubmission on _BookMeetingState {
  Future<void> _send() async {
    if (_people.isEmpty) {
      return designToast(
        context,
        context.tr('calendar.book.pick_person_first'),
      );
    }
    final slot = _slot;
    if (slot == null) {
      return designToast(context, context.tr('calendar.book.pick_time'));
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      return _update(
        () => _titleError = context.tr('calendar.book.title_hint'),
      );
    }
    _update(() => _busy = true);
    try {
      await ref.read(meetingsProvider.notifier).book((
        people: List.of(_people),
        title: title,
        start: slot,
        end: slot.add(Duration(minutes: _minutes)),
        link: _link.text.trim(),
        location: _location.text.trim(),
        note: _note.text.trim(),
      ), conversationId: widget.conversationId);
      if (!mounted) return;
      final toast = _people.length == 1
          ? context.tr(
              'calendar.book.sent',
              namedArgs: {'name': _people.single},
            )
          : context.tr(
              'calendar.book.sent_many',
              namedArgs: {'count': '${_people.length}'},
            );
      Navigator.pop(context);
      designToast(context, toast);
    } catch (error) {
      if (mounted) {
        _update(() => _busy = false);
        designToast(context, taskErrorMessage(context, error));
      }
    }
  }
}
