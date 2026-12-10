import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/voice_capture/voice_capture_sheet.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/journal_controller.dart';
import '../domain/note.dart';
import '../../../shared/widgets/tms_bottom_sheet.dart';

part 'journal_composer.dart';
part 'journal_note_card.dart';

class JournalScreen extends ConsumerStatefulWidget {
  const JournalScreen({super.key});
  @override
  ConsumerState<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends ConsumerState<JournalScreen> {
  static const filters = [
    'journal.all_notes',
    'common.pinned',
    'journal.reminders',
    'common.recent',
  ];
  int tab = 0;

  Future<void> _run(Future<void> Function(JournalController) action) async {
    try {
      await action(ref.read(journalProvider.notifier));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  Future<void> compose() async {
    final draft = await _showJournalComposer(context);
    if (!mounted || draft == null) return;
    await _run((notes) => notes.create(draft));
    if (mounted) setState(() => tab = 0);
  }

  Future<void> _edit(JournalNote note) async {
    final draft = await _showJournalComposer(context, note: note);
    if (mounted && draft != null) {
      await _run((notes) => notes.edit(note, draft));
    }
  }

  bool _matches(JournalNote note, int filter, DateTime week) =>
      switch (filter) {
        1 => note.pinned,
        2 => note.remindAt != null,
        3 => note.updatedAt.isAfter(week),
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(journalProvider);
    final notes = async.value ?? const <JournalNote>[];
    final week = DateTime.now().subtract(const Duration(days: 7));
    final visible = notes.where((n) => _matches(n, tab, week)).toList();
    return DesignPage(
      title: context.tr('common.journal'),
      subtitle: context.tr('journal.yours_alone_not_your_managers'),
      subtitleBelow: true,
      subtitleIcon: TmsIcons.lock,
      actions: [
        DesignIcon(
          icon: TmsIcons.search,
          label: context.tr('journal.search_notes'),
          onPressed: () => TmsRoute.search.open(context),
        ),
      ],
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: context.tr('common.new_note'),
        backgroundColor: DesignColor.purple,
        onPressed: compose,
        child: const Icon(TmsIcons.add, color: DesignColor.ink),
      ),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
      children: [
        _JournalTabs(
          labels: filters.map(context.tr).toList(),
          counts: async.value == null
              ? null
              : [
                  for (var i = 0; i < filters.length; i++)
                    notes.where((n) => _matches(n, i, week)).length,
                ],
          selected: tab,
          onChanged: (i) => setState(() => tab = i),
        ),
        if (async.value == null && !async.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (async.value == null) ...[
          DesignLabel(taskErrorMessage(context, async.error)),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(journalProvider),
          ),
        ] else if (visible.isEmpty)
          DesignEmpty(
            context.tr('journal.no_notes_here'),
            context.tr('journal.new_notes_will_appear_in_your_journal'),
            icon: TmsIcons.note,
          )
        else
          _NoteColumns(
            notes: visible,
            onOpen: _edit,
            onPin: (note) => _run((notes) => notes.togglePin(note)),
          ),
      ],
    );
  }
}

class _JournalTabs extends StatelessWidget {
  const _JournalTabs({
    required this.labels,
    required this.counts,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final List<int>? counts;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: 8,
      children: [
        for (final (i, label) in labels.indexed)
          _JournalTab(
            label: label,
            count: counts?[i],
            selected: i == selected,
            onTap: () => onChanged(i),
          ),
      ],
    ),
  );
}

class _JournalTab extends StatelessWidget {
  const _JournalTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      TmsChip(label: label, selected: selected, onTap: onTap, count: count);
}
