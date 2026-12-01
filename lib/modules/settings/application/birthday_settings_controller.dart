import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/shared_pref_service.dart';
import '../../authentication/application/account_session.dart';
import '../../onboarding/data/profile_setup_repository.dart';

typedef StoredBirthday = ({DateTime? date, bool visible});

/// My saved date of birth and who sees it, for the Settings row and page.
final storedBirthdayProvider =
    NotifierProvider<StoredBirthdayNotifier, StoredBirthday>(
      StoredBirthdayNotifier.new,
    );

class StoredBirthdayNotifier extends Notifier<StoredBirthday> {
  // Written by the preview's profile setup as well.
  static const _dateKey = 'onboarding.birthday';
  static const _visibleKey = 'onboarding.birthday_visible';

  @override
  StoredBirthday build() {
    if (ref.watch(environmentProvider).isLive) {
      final account = ref.watch(accountSessionProvider);
      return (
        date: account?.birthday,
        visible: account?.birthdayVisible ?? true,
      );
    }
    final raw = SharedPreferencesService.getString(key: _dateKey);
    return (
      // The preview starts with the prototype's date until it's changed.
      date: raw == null ? DateTime(1997, 11, 23) : DateTime.tryParse(raw),
      visible:
          !SharedPreferencesService.containsKey(key: _visibleKey) ||
          SharedPreferencesService.getBool(key: _visibleKey),
    );
  }

  Future<void> save(DateTime? date, bool visible) async {
    await guardSession(
      ref,
      () =>
          ref.read(profileSetupRepositoryProvider).saveBirthday(date, visible),
    );
    final session = ref.read(accountSessionProvider.notifier);
    final account = ref.read(accountSessionProvider);
    if (ref.read(environmentProvider).isLive && account != null) {
      session.update(account.withBirthday(date, visible));
    } else {
      state = (date: date, visible: visible);
    }
  }
}

/// The Birthday page's form. Each part stays empty until it's chosen.
class BirthdayDraft {
  const BirthdayDraft({
    this.day,
    this.month,
    this.year,
    this.visible = true,
    this.hasSaved = false,
    this.busy = false,
  });

  final int? day, month, year;
  final bool visible, busy;

  /// Whether a date is saved, so it can be removed.
  final bool hasSaved;

  DateTime? get date => day == null || month == null || year == null
      ? null
      : DateTime(year!, month!, day!);

  /// Days in the chosen month, allowing 29 February until a year is picked.
  int get daysInMonth =>
      month == null ? 31 : DateTime(year ?? 2000, month! + 1, 0).day;

  Iterable<int> get years sync* {
    final now = DateTime.now().year;
    for (var y = now; y >= now - 100; y--) {
      yield y;
    }
  }

  BirthdayDraft copyWith({
    int? day,
    int? month,
    int? year,
    bool? visible,
    bool? hasSaved,
    bool? busy,
  }) => BirthdayDraft(
    day: day ?? this.day,
    month: month ?? this.month,
    year: year ?? this.year,
    visible: visible ?? this.visible,
    hasSaved: hasSaved ?? this.hasSaved,
    busy: busy ?? this.busy,
  );
}

enum BirthdaySave { saved, removed, incomplete, future }

final birthdaySettingsProvider =
    NotifierProvider.autoDispose<BirthdaySettings, BirthdayDraft>(
      BirthdaySettings.new,
    );

class BirthdaySettings extends Notifier<BirthdayDraft> {
  @override
  BirthdayDraft build() {
    final stored = ref.read(storedBirthdayProvider);
    return BirthdayDraft(
      day: stored.date?.day,
      month: stored.date?.month,
      year: stored.date?.year,
      visible: stored.visible,
      hasSaved: stored.date != null,
    );
  }

  void setDay(int day) => state = state.copyWith(day: day);

  void setMonth(int month) {
    final next = state.copyWith(month: month);
    state = _clamp(next);
  }

  void setYear(int year) => state = _clamp(state.copyWith(year: year));

  void setVisible(bool visible) => state = state.copyWith(visible: visible);

  /// Keeps the day inside a shorter month, such as 31 → 30 April.
  BirthdayDraft _clamp(BirthdayDraft draft) =>
      draft.day != null && draft.day! > draft.daysInMonth
      ? draft.copyWith(day: draft.daysInMonth)
      : draft;

  Future<BirthdaySave> save() async {
    final date = state.date;
    if (state.busy) return BirthdaySave.incomplete;
    if (date == null) return BirthdaySave.incomplete;
    if (date.isAfter(DateTime.now())) return BirthdaySave.future;
    return _run(date, BirthdaySave.saved);
  }

  Future<BirthdaySave> remove() => _run(null, BirthdaySave.removed);

  Future<BirthdaySave> _run(DateTime? date, BirthdaySave outcome) async {
    state = state.copyWith(busy: true);
    try {
      await ref.read(storedBirthdayProvider.notifier).save(date, state.visible);
      if (ref.mounted) {
        state = date == null
            ? BirthdayDraft(visible: state.visible)
            : state.copyWith(hasSaved: true, busy: false);
      }
      return outcome;
    } finally {
      if (ref.mounted && state.busy) state = state.copyWith(busy: false);
    }
  }
}
