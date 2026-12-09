import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/design_widgets.dart';
import '../design/tms_icons.dart';
import '../kit/kit.dart';
import '../kit/kit_controls.dart';
import 'tms_bottom_sheet.dart';

part 'tms_member_picker_sheet.dart';

/// A workspace member to pick: their user [id], [name], and a [detail] line
/// such as their job title or email.
typedef TmsMember = ({String id, String name, String detail});

/// A field that picks one or several workspace members from a searchable
/// sheet, so it stays usable with hundreds of people. [selected] holds the
/// picked ids; each change calls [onChanged] straight away. Pass
/// [multiple] false to pick one person, which closes the sheet on a tap;
/// tapping the picked person again clears it. [onInvite] adds "Invite
/// someone new" to the sheet.
class TmsMemberPicker extends StatelessWidget {
  const TmsMemberPicker({
    super.key,
    required this.title,
    required this.people,
    required this.selected,
    required this.onChanged,
    this.multiple = true,
    this.placeholder,
    this.meId,
    this.onInvite,
    this.enabled = true,
  });

  /// The sheet's heading, usually the field's label.
  final String title;
  final List<TmsMember> people;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool multiple, enabled;
  final String? placeholder;

  /// The signed-in user's id, marked "You" in the list.
  final String? meId;
  final VoidCallback? onInvite;

  Future<void> _open(BuildContext context) => showTmsBottomSheet<void>(
    context: context,
    expand: true,
    showDragHandle: true,
    radius: 30,
    builder: (_) => _MemberSheet(picker: this),
  );

  @override
  Widget build(BuildContext context) {
    final chosen = [
      for (final person in people)
        if (selected.contains(person.id)) person,
    ];
    final hint =
        placeholder ??
        context.tr(
          multiple ? 'member_picker.pick_many' : 'member_picker.pick_one',
        );
    return Semantics(
      button: true,
      label: title,
      value: chosen.map((p) => p.name).join(', '),
      child: Material(
        color: context.panel,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: enabled ? () => _open(context) : null,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
            decoration: BoxDecoration(
              border: Border.all(color: context.outline),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: chosen.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            hint,
                            style: TextStyle(
                              fontSize: 15,
                              color: context.muted,
                            ),
                          ),
                        )
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final person in chosen.take(4))
                              _ChosenPill(person: person, short: multiple),
                            if (chosen.length > 4)
                              Text(
                                context.tr(
                                  'member_picker.more',
                                  namedArgs: {'n': '${chosen.length - 4}'},
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: context.muted,
                                ),
                              ),
                          ],
                        ),
                ),
                Icon(TmsIcons.chevronDown, size: 16, color: context.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChosenPill extends StatelessWidget {
  const _ChosenPill({required this.person, required this.short});

  final TmsMember person;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final (initials, color) = kitPerson(person.name);
    return Container(
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.fromLTRB(3, 3, 10, 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          DesignAvatar(initials, color: color, size: 22),
          Flexible(
            child: Text(
              short ? person.name.split(' ').first : person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
