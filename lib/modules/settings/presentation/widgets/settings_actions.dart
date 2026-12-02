part of '../settings_screen.dart';

extension on _SettingsScreenState {
  SettingsActions get _actions => ref.read(settingsActionsProvider);

  String _error(BuildContext context, Object error) => error is AccountFailure
      ? error.type.localizedMessage(context)
      : context.tr('network.errors.unknown');

  /// Runs a save and shows why it failed, if it did.
  Future<void> _save(BuildContext context, Future<void> Function() save) async {
    try {
      await save();
    } catch (error) {
      if (context.mounted) designToast(context, _error(context, error));
    }
  }

  void _notice(BuildContext context, String key, bool on) => _save(
    context,
    () => ref.read(settingsNoticesProvider.notifier).toggle(key, on),
  );

  Future<void> _theme(BuildContext context, ThemeMode mode) async {
    if (savingTheme) return;
    savingTheme = true;
    try {
      await _save(context, () => _actions.saveTheme(mode));
    } finally {
      savingTheme = false;
    }
  }

  Future<void> _signOut(BuildContext context) => confirmSignOut(context, ref);

  /// The Birthday row: the date and who sees it, never the year.
  String _birthday(BuildContext context) {
    final stored = ref.watch(storedBirthdayProvider);
    final date = stored.date;
    if (date == null) return context.tr('settings.birthday_not_set');
    return context.tr(
      stored.visible ? 'settings.birthday_detail' : 'settings.birthday_private',
      namedArgs: {
        'date': DateFormat('d MMMM', context.locale.toString()).format(date),
      },
    );
  }
}
