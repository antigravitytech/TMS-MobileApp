part of '../more_screen.dart';

/// Square workspace logo with initials (`.ws-logo`).
class _Logo extends StatelessWidget {
  const _Logo(this.name, {this.color = DesignColor.teal});
  final String name;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Text(
      name
          .replaceFirst(RegExp(r'^The\s+'), '')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .take(2)
          .map((w) => w[0].toUpperCase())
          .join(),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 13,
        color: DesignColor.ink,
      ),
    ),
  );
}

/// Family workspace card: logo, "Family workspace" above the name, Switch.
// Kept for the workspace switcher, which is hidden on More for now.
// ignore: unused_element
class _FamilyWorkspaceTile extends StatelessWidget {
  const _FamilyWorkspaceTile({
    required this.name,
    required this.label,
    required this.color,
    required this.onSwitch,
  });
  final String name, label;
  final Color color;
  final VoidCallback onSwitch;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onSwitch,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        spacing: 12,
        children: [
          _Logo(name, color: color),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            context.tr('more.switch'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: context.lavender,
            ),
          ),
        ],
      ),
    ),
  );
}
