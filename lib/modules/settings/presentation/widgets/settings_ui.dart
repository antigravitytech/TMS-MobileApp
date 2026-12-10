import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';

/// Asks before leaving a form with unsaved edits.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.dirty,
    required this.child,
  });
  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final leave = await showTmsConfirmDialog(
        context,
        title: context.tr('settings.discard.title'),
        message: context.tr('settings.discard.body'),
        confirmLabel: context.tr('settings.discard.confirm'),
        icon: TmsIcons.edit,
        destructive: true,
      );
      if (leave) navigator.pop();
    },
    child: child,
  );
}

/// A small capitalised label above a settings group.
class SettingsHeading extends StatelessWidget {
  const SettingsHeading(this.label, {super.key, this.icon});
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Row(
      spacing: 6,
      children: [
        if (icon != null) Icon(icon, size: 14, color: context.muted),
        Flexible(
          child: Text(
            label.toUpperCase(),
            style: TextStyle(
              color: context.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Rows in one rounded card with hairline dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.panel,
      border: Border.all(color: context.outline),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0)
              Divider(height: 1, color: context.outline.withValues(alpha: .08)),
            child,
          ],
        ],
      ),
    ),
  );
}

/// A tinted rounded square holding a row's icon.
class SettingsIcon extends StatelessWidget {
  const SettingsIcon(this.icon, this.color, {super.key, this.size = 44});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      border: Border.all(color: color.withValues(alpha: .22)),
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(icon, size: size * .45, color: color),
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.detail,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
  });
  final String title;
  final String? detail;
  final Widget? leading, trailing;
  final VoidCallback? onTap;

  /// Dims the row when its master switch is off.
  final bool enabled;
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: enabled ? 1 : .45,
    duration: DesignMotion.duration(context, DesignMotion.fast),
    child: InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            ?leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                  if (detail case final sub?)
                    Text(
                      sub,
                      style: TextStyle(
                        color: context.muted,
                        fontSize: 12,
                        height: 1.4,
                        letterSpacing: 0,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
            if (onTap != null)
              Icon(TmsIcons.chevronNext, size: 15, color: context.muted),
          ],
        ),
      ),
    ),
  );
}

/// The app's pill switch. [compact] fits two side by side in a row.
class SettingsToggle extends StatelessWidget {
  const SettingsToggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });
  final String label;
  final bool value, compact;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    final width = compact ? 42.0 : 52.0;
    final height = compact ? 26.0 : 32.0;
    final knob = height - 6;
    final duration = DesignMotion.duration(context, DesignMotion.fast);
    return Semantics(
      label: label,
      toggled: value,
      enabled: onChanged != null,
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: width + (compact ? 10 : 0),
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              height: height,
              width: width,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value
                    ? DesignColor.purple
                    : context.dark
                    ? const Color(0xff3f424d)
                    : const Color(0xffd5d8e6),
                borderRadius: BorderRadius.circular(height / 2),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: DesignMotion.curve,
                alignment: value
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0xffe9e9ed),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x66000000),
                        offset: Offset(0, 2),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: SizedBox.square(dimension: knob),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// My photo, or my initials on lavender when there's none.
class SettingsAvatar extends StatelessWidget {
  const SettingsAvatar({
    super.key,
    required this.initials,
    this.bytes,
    this.url,
    this.size = 36,
    this.ring = false,
  });
  final String initials;
  final Uint8List? bytes;
  final String? url;
  final double size;

  /// A purple ring, as on the profile page.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final remote = Uri.tryParse(url ?? '');
    final ImageProvider? image = bytes != null
        ? MemoryImage(bytes!)
        : remote != null && remote.scheme == 'https' && remote.host.isNotEmpty
        ? NetworkImage(remote.toString())
        : null;
    final avatar = CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xffc4bdf6),
      foregroundColor: DesignColor.ink,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(
        initials,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * .32),
      ),
    );
    if (!ring) return avatar;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: DesignColor.purple, width: 2),
      ),
      child: avatar,
    );
  }
}
