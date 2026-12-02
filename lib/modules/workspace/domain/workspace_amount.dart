int? parseWorkspaceAmount(String raw) {
  final match = RegExp(
    r'^(\d{1,10})(?:[.,](\d{1,2}))?$',
  ).firstMatch(raw.trim());
  if (match == null) return null;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}
