part of '../task_detail_screen.dart';

/// Workspace people matching the `@` word being typed, above the composer.
/// Picking one puts their name in the comment and tags them.
class _MentionPanel extends ConsumerWidget {
  const _MentionPanel({required this.query, required this.onPick});
  final String query;
  final ValueChanged<TaskPerson> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(taskOptionsProvider).value?.people;
    if (people == null) return const LinearProgressIndicator(minHeight: 2);
    final matches = mentionMatches(people, query);
    if (matches.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      constraints: const BoxConstraints(maxHeight: 220),
      decoration: BoxDecoration(
        color: context.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.outline),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 6),
        children: [
          for (final p in matches)
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: kitPerson(p.name).$2,
                child: Text(
                  kitPerson(p.name).$1,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: DesignColor.ink,
                  ),
                ),
              ),
              title: Text(p.name),
              onTap: () => onPick(p),
            ),
        ],
      ),
    );
  }
}
