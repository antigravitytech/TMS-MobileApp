import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/admin_controller.dart';
import '../domain/admin.dart';
import 'widgets/admin_ui.dart';

/// Who reports to whom, as a tree that folds open.
class OrganogramScreen extends ConsumerStatefulWidget {
  const OrganogramScreen({super.key});
  @override
  ConsumerState<OrganogramScreen> createState() => _OrganogramScreenState();
}

class _OrganogramScreenState extends ConsumerState<OrganogramScreen> {
  final _search = TextEditingController();

  /// Folded branches, by person id. Everything starts open.
  final _folded = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// [node] and the open branches below it, with their depth.
  Iterable<(OrgNode, int)> _rows(OrgNode node, int depth) sync* {
    yield (node, depth);
    if (_folded.contains(node.id)) return;
    for (final c in node.children) {
      yield* _rows(c, depth + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(organogramProvider);
    final roots = async.value;
    final query = _search.text.trim().toLowerCase();
    final rows = [for (final r in roots ?? const <OrgNode>[]) ..._rows(r, 0)];
    final people = roots?.fold<int>(roots.length, (n, r) => n + r.size) ?? 0;
    return DesignPage(
      title: context.tr('admin.org.title'),
      subtitle: roots == null
          ? null
          : context.plural('admin.members.subtitle', people),
      subtitleBelow: true,
      children: [
        if (roots == null && !async.hasError)
          const AdminLoading()
        else if (roots == null)
          AdminError(
            message: taskErrorMessage(context, async.error),
            onRetry: () => ref.invalidate(organogramProvider),
          )
        else ...[
          KitInput(
            controller: _search,
            hint: context.tr('admin.org.find'),
            onChanged: (_) => setState(() {}),
          ),
          if (rows.isEmpty)
            DesignEmpty(
              context.tr('common.nothing_here'),
              context.tr('admin.org.empty'),
              icon: TmsIcons.groups,
            )
          else
            DesignCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final (node, depth) in rows)
                    _Person(
                      key: ValueKey(node.id),
                      node: node,
                      depth: depth,
                      folded: _folded.contains(node.id),
                      match:
                          query.isNotEmpty &&
                          (node.name.toLowerCase().contains(query) ||
                              node.jobTitle.toLowerCase().contains(query)),
                      dim: query.isNotEmpty,
                      onToggle: node.children.isEmpty
                          ? null
                          : () => setState(() {
                              if (!_folded.remove(node.id)) {
                                _folded.add(node.id);
                              }
                            }),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({
    super.key,
    required this.node,
    required this.depth,
    required this.folded,
    required this.match,
    required this.dim,
    this.onToggle,
  });
  final OrgNode node;
  final int depth;
  final bool folded, match, dim;
  final VoidCallback? onToggle;
  @override
  Widget build(BuildContext context) {
    final face = kitPerson(node.name);
    final indent = 14.0 + 22.0 * depth.clamp(0, 6);
    return Opacity(
      opacity: dim && !match ? .45 : 1,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          color: match ? DesignColor.purple.withValues(alpha: .12) : null,
          padding: EdgeInsets.fromLTRB(indent, 8, 12, 8),
          child: Row(
            spacing: 12,
            children: [
              if (depth > 0)
                Container(width: 2, height: 30, color: context.outline),
              DesignAvatar(face.$1, color: face.$2, size: 38),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      node.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (node.jobTitle.isNotEmpty) DesignLabel(node.jobTitle),
                  ],
                ),
              ),
              if (node.children.isNotEmpty) ...[
                Text(
                  context.plural('admin.org.reports', node.children.length),
                  style: TextStyle(fontSize: 12, color: context.muted),
                ),
                Icon(
                  folded ? TmsIcons.chevronDown : TmsIcons.chevronUp,
                  size: 18,
                  color: context.muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
