import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/kit/kit.dart';

class IndividualKpiGrid extends StatelessWidget {
  const IndividualKpiGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext c) => Column(
    spacing: 10,
    children: [
      for (var i = 0; i < children.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(child: children[i]),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox(),
              ),
            ],
          ),
        ),
    ],
  );
}

class IndividualCount extends StatelessWidget {
  const IndividualCount(this.n, {super.key});
  final int n;
  @override
  Widget build(BuildContext c) => Container(
    constraints: const BoxConstraints(minWidth: 22),
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 7),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Text(
      '$n',
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

/// A Home section's title, with an optional count and a link on the right.
class IndividualHeading extends StatelessWidget {
  const IndividualHeading(
    this.title, {
    super.key,
    this.count,
    this.link,
    this.onLink,
  });
  final String title;
  final int? count;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext c) => Row(
    children: [
      Flexible(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      if (count case final n?) ...[
        const SizedBox(width: 8),
        IndividualCount(n),
      ],
      const Spacer(),
      if (link case final text?)
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: onLink,
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: c.lavender,
              ),
            ),
          ),
        ),
    ],
  );
}

final individualHeaderColor = KitColor.avatar(5);

/// `.ws-logo` square with the workspace's initials.
class IndividualLogo extends StatelessWidget {
  const IndividualLogo(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext c) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: individualHeaderColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      kitPerson(name).$1,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: DesignColor.ink,
      ),
    ),
  );
}

class IndividualGreeting extends StatelessWidget {
  const IndividualGreeting(this.firstName, {super.key});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    final greeting = context.tr('home.greeting').split('{name}');
    return Text.rich(
      TextSpan(
        text: greeting.first,
        children: [
          for (final suffix in greeting.skip(1)) ...[
            TextSpan(
              text: firstName,
              style: TextStyle(color: context.lavender),
            ),
            TextSpan(text: suffix),
          ],
        ],
      ),
      style: const TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.12,
        letterSpacing: -.7,
      ),
    );
  }
}
