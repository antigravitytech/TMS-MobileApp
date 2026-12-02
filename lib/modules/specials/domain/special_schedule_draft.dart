class SpecialScheduleDraft {
  const SpecialScheduleDraft({
    required this.title,
    this.date,
    this.time,
    this.venue = '',
    this.lead = '',
    this.note = '',
  });

  final String title, venue, lead, note;
  final DateTime? date;
  final String? time;
}
