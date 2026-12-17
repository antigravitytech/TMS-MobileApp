import 'package:easy_localization/easy_localization.dart';
import '../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_search_field.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/voice_capture/voice_capture_sheet.dart';
import '../../../router/tms_routes.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../voice/application/voice_handoff.dart';
import '../application/journal_controller.dart';
import '../domain/note.dart';
import '../../../shared/widgets/tms_bottom_sheet.dart';

part 'journal_composer.dart';
part 'journal_note_card.dart';
part 'journal_note_actions.dart';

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
    'journal.archive',
    'journal.trash',
  ];
  int tab = 0;

  /// What I'm searching my notes for, while the search box is open.
  String? _search;

  /// The Archive and Trash tabs load their own shelf.
  JournalShelf get _shelf => switch (tab) {
    4 => JournalShelf.archived,
    5 => JournalShelf.trashed,
    _ => JournalShelf.active,
  };

  Future<void> _run(Future<void> Function(JournalController) action) async {
    try {
      await action(ref.read(journalProvider.notifier));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  void initState() {
    super.initState();
    // "Make a note to call the bank" opens the composer with the words.
    final voice = ref
        .read(voiceHandoffProvider.notifier)
        .take(TmsRoute.journal.name);
    if (voice?.action == 'new_note') {
      final text = voice?.params['text'];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) compose(body: text is String ? text : null);
      });
    }
  }

  Future<void> compose({String? body}) async {
    final draft = await _showJournalComposer(context, body: body);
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
    final mine = ref.watch(journalProvider);
    final notes = mine.value ?? const <JournalNote>[];
    final search = _search?.trim() ?? '';
    final async = _shelf == JournalShelf.active && search.isEmpty
        ? mine
        : ref.watch(journalShelfProvider((shelf: _shelf, search: search)));
    final week = DateTime.now().subtract(const Duration(days: 7));
    final visible = (async.value ?? const <JournalNote>[])
        .where((n) => tab > 3 || _matches(n, tab, week))
        .toList();
    return DesignPage(
      title: context.tr('common.journal'),
      subtitle: context.tr('journal.yours_alone_not_your_managers'),
      subtitleBelow: true,
      subtitleIcon: TmsIcons.lock,
      actions: [
        DesignIcon(
          icon: _search == null ? TmsIcons.search : TmsIcons.close,
          label: context.tr(
            _search == null ? 'journal.search_notes' : 'journal.close_search',
          ),
          onPressed: () =>
              setState(() => _search = _search == null ? '' : null),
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
        if (_search != null)
          TmsSearchField(
            hint: context.tr('journal.search_hint'),
            clearLabel: context.tr('journal.clear_search'),
            onChanged: (v) => setState(() => _search = v),
          ),
        _JournalTabs(
          labels: filters.map(context.tr).toList(),
          counts: mine.value == null || search.isNotEmpty
              ? null
              : [
                  for (var i = 0; i < 4; i++)
                    notes.where((n) => _matches(n, i, week)).length,
                ],
          selected: tab,
          onChanged: (i) => setState(() => tab = i),
        ),
        if (_shelf == JournalShelf.trashed && search.isEmpty)
          _TrashBar(
            empty: visible.isEmpty,
            onEmpty: () => _run((notes) => notes.emptyTrash()),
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
            onPressed: () => ref
              ..invalidate(journalProvider)
              ..invalidate(journalShelfProvider),
          ),
        ] else if (visible.isEmpty)
          DesignEmpty(
            context.tr('journal.no_notes_here'),
            context.tr(switch (_shelf) {
              _ when search.isNotEmpty => 'journal.no_matches',
              JournalShelf.archived => 'journal.archive_empty',
              JournalShelf.trashed => 'journal.trash_empty',
              JournalShelf.active =>
                'journal.new_notes_will_appear_in_your_journal',
            }),
            icon: TmsIcons.note,
          )
        else
          _NoteColumns(
            notes: visible,
            shelved: _shelf != JournalShelf.active,
            onOpen: (note) =>
                _shelf == JournalShelf.trashed ? _actions(note) : _edit(note),
            onMore: _actions,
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

  /// Counts for the first tabs; the shelves have none.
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
            count: i < (counts?.length ?? 0) ? counts![i] : null,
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
