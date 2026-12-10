import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../domain/admin.dart';

/// The page header's purple add button.
class AdminAddButton extends StatelessWidget {
  const AdminAddButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 48,
    child: IconButton.filled(
      style: IconButton.styleFrom(
        backgroundColor: DesignColor.purple,
        foregroundColor: DesignColor.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      tooltip: tooltip,
      icon: const Icon(TmsIcons.add, size: 24),
      onPressed: onPressed,
    ),
  );
}

class AdminLoading extends StatelessWidget {
  const AdminLoading({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(40),
    child: Center(child: CircularProgressIndicator()),
  );
}

class AdminError extends StatelessWidget {
  const AdminError({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DesignEmpty(
        context.tr('admin.load_failed'),
        message,
        icon: TmsIcons.warning,
      ),
      DesignButton(
        context.tr('admin.try_again'),
        secondary: true,
        onPressed: onRetry,
      ),
    ],
  );
}

Color memberRoleColor(MemberRole role) => switch (role) {
  MemberRole.owner => DesignColor.amber,
  MemberRole.admin => DesignColor.purple,
  MemberRole.member => DesignColor.teal,
};

/// A small tinted pill naming the role.
class MemberRoleTag extends StatelessWidget {
  const MemberRoleTag({super.key, required this.role});
  final MemberRole role;
  @override
  Widget build(BuildContext context) {
    final color = memberRoleColor(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        context.tr('admin.members.roles.${role.name}'),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: context.dark ? color : Color.lerp(color, DesignColor.ink, .5),
        ),
      ),
    );
  }
}

class MemberStatusLabel extends StatelessWidget {
  const MemberStatusLabel({super.key, required this.status});
  final MemberStatus status;
  @override
  Widget build(BuildContext context) => Text(
    context.tr('admin.members.status.${status.name}'),
    style: TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: status == MemberStatus.suspended
          ? DesignColor.red
          : DesignColor.amber,
    ),
  );
}

/// A row with a label, helper text and a switch.
class AdminSwitch extends StatelessWidget {
  const AdminSwitch({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    value: value,
    onChanged: onChanged,
    activeThumbColor: DesignColor.purple,
    title: Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: subtitle == null ? null : DesignLabel(subtitle!),
  );
}
