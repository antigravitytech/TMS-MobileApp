part of '../settings_screen.dart';

class _ThemeSegments extends StatelessWidget {
  const _ThemeSegments({required this.mode, required this.select});
  final ThemeMode mode;
  final ValueChanged<ThemeMode> select;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.panel,
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      spacing: 4,
      children: [
        for (final option in _SettingsScreenState.modes)
          Expanded(
            child: Semantics(
              selected: mode == option,
              child: AnimatedContainer(
                duration: DesignMotion.duration(context, DesignMotion.fast),
                decoration: BoxDecoration(
                  color: mode == option ? context.raised : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    foregroundColor: mode == option
                        ? context.foreground
                        : context.muted,
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13.5,
                      letterSpacing: 0,
                    ),
                  ),
                  onPressed: () => select(option),
                  child: Text(context.tr('settings.${option.name}')),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
