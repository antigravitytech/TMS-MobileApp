part of 'church_first_timer_forms.dart';

/// A first-timer's follow-up: their stage, how to reach them, who follows
/// up and the notes so far. Managers move stages, assign and add notes.
Future<void> showFirstTimerDetails(
  BuildContext context, {
  required String workspaceId,
  required String churchName,
  required WorkspaceRecord record,
  required ChurchController actions,
}) => designSheet<void>(
  context,
  title: record.title,
  builder: (_) => _FirstTimerDetails(
    workspaceId: workspaceId,
    churchName: churchName,
    id: record.id,
    actions: actions,
  ),
);

/// Stage colours, New to Member.
Color firstTimerTone(BuildContext c, int stage) => [
  KitColor.overdue,
  KitColor.submitted,
  KitColor.progress,
  DesignColor.purple,
  KitColor.done,
][stage.clamp(0, 4)];

class _FirstTimerDetails extends ConsumerStatefulWidget {
  const _FirstTimerDetails({
    required this.workspaceId,
    required this.churchName,
    required this.id,
    required this.actions,
  });
  final String workspaceId, churchName, id;
  final ChurchController actions;
  @override
  ConsumerState<_FirstTimerDetails> createState() => _FirstTimerDetailsState();
}

class _FirstTimerDetailsState extends ConsumerState<_FirstTimerDetails> {
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _saving = true);
    final ok = await action();
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) designToast(context, context.tr('workspaces.try_again'));
  }

  @override
  Widget build(BuildContext c) {
    final f = ref.watch(
      churchFirstTimerProvider((widget.workspaceId, widget.id)),
    );
    if (f == null) return const SizedBox.shrink();
    final manage = ref.watch(churchCanManageProvider(widget.workspaceId));
    final people = churchPickerMembers(ref, widget.workspaceId);
    final me = ref.watch(accountSessionProvider)?.id;
    final names = {for (final p in people) p.id: p.name};
    final locale = c.locale.toString();
    final phone = f.fields['phone'] ?? '';
    final email = f.fields['email'] ?? '';
    final notes = firstTimerNotes(f);
    final first = f.title.split(' ').first;
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(
          [
            if (f.date case final date?)
              c.tr(
                'church.live.first_came_on',
                namedArgs: {'date': DateFormat.MMMMd(locale).format(date)},
              ),
            ?f.fields['cameWith'],
            if (f.notes.isNotEmpty)
              c.tr('church.live.interested', namedArgs: {'unit': f.notes}),
          ].join(' · '),
        ),
        Row(
          spacing: 4,
          children: [
            for (final (i, stage) in firstTimerStages.indexed)
              Expanded(
                child: Semantics(
                  button: manage,
                  selected: f.stage == i,
                  child: InkWell(
                    onTap: manage && !_saving && f.stage != i
                        ? () => _run(() => widget.actions.setStage(f, i))
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        spacing: 6,
                        children: [
                          AnimatedContainer(
                            duration: DesignMotion.fast,
                            height: 6,
                            decoration: BoxDecoration(
                              color: f.stage >= i
                                  ? firstTimerTone(c, f.stage)
                                  : c.foreground.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Text(
                            c.tr('church.stages.$stage'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: f.stage == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: f.stage == i ? c.foreground : c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (phone.isNotEmpty || email.isNotEmpty)
          TmsFormSection(
            label: c.tr('church.live.reach'),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (phone.isNotEmpty) ...[
                  TmsChip(
                    label: phone,
                    icon: TmsIcons.phone,
                    onTap: () => BrowserService.open(
                      Uri(scheme: 'tel', path: phone.replaceAll(' ', '')),
                    ),
                  ),
                  TmsChip(
                    label: c.tr('church.live.whatsapp'),
                    icon: TmsIcons.chat,
                    onTap: () => BrowserService.open(
                      Uri.https('wa.me', phone.replaceAll(RegExp(r'\D'), ''), {
                        'text': c.tr(
                          'church.live.wa_message',
                          namedArgs: {
                            'name': first,
                            'church': widget.churchName,
                          },
                        ),
                      }),
                    ),
                  ),
                ],
                if (email.isNotEmpty)
                  TmsChip(
                    label: email,
                    icon: TmsIcons.email,
                    onTap: () =>
                        BrowserService.open(Uri(scheme: 'mailto', path: email)),
                  ),
              ],
            ),
          ),
        TmsFormSection(
          label: c.tr('church.live.follow_up'),
          child: manage && people.isNotEmpty
              ? TmsMemberPicker(
                  title: c.tr('church.live.follow_up'),
                  people: people,
                  multiple: false,
                  meId: me,
                  enabled: !_saving,
                  placeholder: c.tr('church.live.pick_follow_up'),
                  selected: {?f.fields['followUpId']},
                  onChanged: (ids) => _run(
                    () => widget.actions.assignFollowUp(
                      f,
                      ids.firstOrNull,
                      names[ids.firstOrNull] ?? '',
                    ),
                  ),
                )
              : Text(
                  (f.fields['followsUp'] ?? '').isEmpty
                      ? c.tr('church.nobody')
                      : f.fields['followsUp']!,
                ),
        ),
        TmsFormSection(
          label: c.tr('church.live.notes'),
          child: Column(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (notes.isEmpty) DesignLabel(c.tr('church.live.no_notes')),
              for (final n in notes.reversed)
                KitCard(
                  child: Column(
                    spacing: 4,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.text, style: const TextStyle(height: 1.45)),
                      Text(
                        [
                          if (n.at case final at?)
                            DateFormat.MMMd(locale).add_jm().format(at),
                          ?names[n.byId],
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
              if (manage) ...[
                TmsTextField(
                  label: c.tr('church.live.add_note'),
                  hideLabel: true,
                  hint: c.tr('church.live.note_hint'),
                  controller: _note,
                  enabled: !_saving,
                  minLines: 2,
                  maxLines: 4,
                ),
                TmsButton(
                  label: c.tr('church.live.add_note'),
                  busy: _saving,
                  outlined: true,
                  onPressed: _saving
                      ? null
                      : () => _run(() async {
                          final ok = await widget.actions.addFollowUpNote(
                            f,
                            _note.text,
                            me,
                          );
                          if (ok) _note.clear();
                          return ok || _note.text.trim().isEmpty;
                        }),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
