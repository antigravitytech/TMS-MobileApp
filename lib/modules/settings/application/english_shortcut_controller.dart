import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/shared_pref_service.dart';

/// Where the "English" shortcut sits: which side and how far down, as a
/// fraction of the space it may use. The person can drag it out of the way.
class EnglishShortcutPlace {
  const EnglishShortcutPlace({this.right = true, this.y = .58});
  final bool right;

  /// 0 is the top of the allowed band, 1 the bottom.
  final double y;
}

final englishShortcutProvider =
    NotifierProvider<EnglishShortcutNotifier, EnglishShortcutPlace>(
      EnglishShortcutNotifier.new,
    );

class EnglishShortcutNotifier extends Notifier<EnglishShortcutPlace> {
  static const _rightKey = 'language_shortcut.right';
  static const _yKey = 'language_shortcut.y';

  @override
  EnglishShortcutPlace build() => EnglishShortcutPlace(
    right:
        !SharedPreferencesService.containsKey(key: _rightKey) ||
        SharedPreferencesService.getBool(key: _rightKey),
    y: (SharedPreferencesService.getDouble(key: _yKey) ?? .58).clamp(0, 1),
  );

  /// Follows a drag without saving.
  void drag(double y) =>
      state = EnglishShortcutPlace(right: state.right, y: y.clamp(0, 1));

  /// Docks to the nearer side when the drag ends, and remembers the spot.
  Future<void> settle({required bool right}) async {
    state = EnglishShortcutPlace(right: right, y: state.y);
    await SharedPreferencesService.setBool(key: _rightKey, value: right);
    await SharedPreferencesService.setDouble(key: _yKey, value: state.y);
  }
}
