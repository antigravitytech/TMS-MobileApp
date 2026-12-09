part of 'tms_member_picker.dart';

/// The searchable list behind [TmsMemberPicker].
class _MemberSheet extends StatefulWidget {
  const _MemberSheet({required this.picker});

  final TmsMemberPicker picker;

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  late var _selected = {...widget.picker.selected};
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _set(Set<String> ids) {
    setState(() => _selected = ids);
    widget.picker.onChanged(ids);
  }

  void _toggle(String id) {
    if (!widget.picker.multiple) {
      _set(_selected.contains(id) ? <String>{} : {id});
      Navigator.pop(context);
      return;
    }
    _set(
      _selected.contains(id)
          ? ({..._selected}..remove(id))
          : {..._selected, id},
    );
  }

  @override
  Widget build(BuildContext c) {
    final picker = widget.picker;
    final query = _query.text.trim().toLowerCase();
    final list = [
      for (final person in picker.people)
        if (query.isEmpty ||
            '${person.name} ${person.detail}'.toLowerCase().contains(query))
          person,
    ];
    final others = picker.people.where((p) => p.id != picker.meId);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: DesignTitle(picker.title),
            ),
            if (others.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: KitInput(
                  controller: _query,
                  hint: c.tr('member_picker.search'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            Expanded(
              child: others.isEmpty
                  ? DesignEmpty(
                      c.tr('member_picker.empty'),
                      c.tr('member_picker.empty_body'),
                      icon: TmsIcons.addPerson,
                    )
                  : list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        c.tr('member_picker.none', namedArgs: {'q': query}),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.muted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _MemberRow(
                        person: list[i],
                        me: list[i].id == picker.meId,
                        on: _selected.contains(list[i].id),
                        onTap: () => _toggle(list[i].id),
                      ),
                    ),
            ),
            Divider(height: 1, color: c.outline),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
              child: Row(
                spacing: 4,
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: picker.onInvite == null
                          ? null
                          : TextButton.icon(
                              onPressed: () {
                                Navigator.pop(c);
                                picker.onInvite!();
                              },
                              icon: const Icon(TmsIcons.addPerson, size: 16),
                              label: Text(
                                c.tr('member_picker.invite'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                    ),
                  ),
                  if (_selected.isNotEmpty) ...[
                    if (picker.multiple)
                      Text(
                        c.plural('member_picker.selected', _selected.length),
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                    IconButton(
                      tooltip: c.tr('member_picker.clear'),
                      icon: const Icon(TmsIcons.close, size: 16),
                      onPressed: () => _set(<String>{}),
                    ),
                  ],
                  if (picker.multiple)
                    DesignButton(
                      c.tr('member_picker.done'),
                      onPressed: () => Navigator.pop(c),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.person,
    required this.me,
    required this.on,
    required this.onTap,
  });

  final TmsMember person;
  final bool me, on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext c) {
    final (initials, color) = kitPerson(person.name);
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: on
                ? DesignColor.purple.withValues(alpha: .12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            spacing: 12,
            children: [
              DesignAvatar(initials, color: color, size: 38),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: person.name,
                        children: [
                          if (me)
                            TextSpan(
                              text: ' · ${c.tr('member_picker.you')}',
                              style: TextStyle(
                                color: c.muted,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (person.detail.isNotEmpty)
                      Text(
                        person.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: DesignMotion.fast,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? DesignColor.purple : Colors.transparent,
                  border: on ? null : Border.all(color: c.muted, width: 1.5),
                ),
                child: on
                    ? const Icon(TmsIcons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
