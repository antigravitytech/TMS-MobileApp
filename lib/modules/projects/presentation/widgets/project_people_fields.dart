import '../../data/projects_repository.dart' show projectColors;
import '../../application/project_members_controller.dart' show parseEmails;
import 'project_ui.dart';

/// Taps people on and off. Everyone stays visible, so it's clear who could
/// still be added.
class PeopleToggle extends StatelessWidget {
  const PeopleToggle({
    super.key,
    required this.people,
    required this.selected,
    required this.nameOf,
    required this.onChanged,
    this.photoOf,
  });
  final List<String> people, selected;
  final String Function(String id) nameOf;
  final String? Function(String id)? photoOf;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final id in people)
        TmsChip(
          label: nameOf(id),
          selected: selected.contains(id),
          leading: PersonFace(nameOf(id), size: 22, photo: photoOf?.call(id)),
          onTap: () => onChanged([
            for (final s in selected)
              if (s != id) s,
            if (!selected.contains(id)) id,
          ]),
        ),
    ],
  );
}

/// Who confirms the work, as many people as needed. From Intermediate up,
/// it can need one of them or all of them.
class ConfirmersField extends StatelessWidget {
  const ConfirmersField({
    super.key,
    required this.people,
    required this.selected,
    required this.everyone,
    required this.mode,
    required this.nameOf,
    required this.onChanged,
    required this.onEveryone,
    this.photoOf,
  });
  final List<String> people, selected;
  final bool everyone;
  final String mode;
  final String Function(String id) nameOf;
  final String? Function(String id)? photoOf;
  final ValueChanged<List<String>> onChanged;
  final ValueChanged<bool> onEveryone;

  @override
  Widget build(BuildContext context) {
    final rule = mode != 'Simple';
    final n = selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        PeopleToggle(
          people: people,
          selected: selected,
          nameOf: nameOf,
          photoOf: photoOf,
          onChanged: onChanged,
        ),
        if (rule && n > 1)
          KitSegment<bool>(
            values: const [false, true],
            selected: everyone,
            label: (all) =>
                context.tr(all ? 'project.cf.all' : 'project.cf.any'),
            onChanged: onEveryone,
          ),
        DesignLabel(switch (n) {
          0 => context.tr('project.cf.none'),
          1 => context.tr('project.cf.one'),
          _ => context.plural(
            rule && everyone ? 'project.cf.all_hint' : 'project.cf.any_hint',
            n,
          ),
        }),
      ],
    );
  }
}

/// Asks for a role, with what each can do. Null when nothing was picked.
Future<String?> pickProjectRole(
  BuildContext context, {
  required String mode,
  String? current,
}) => designSheet<String>(
  context,
  title: context.tr('project.people.role'),
  builder: (sheet) => DesignSection(
    children: [
      for (final role in projectRolesFor(mode, current))
        DesignTile(
          title: roleName(context, role),
          subtitle: context.tr('project.role.$role.hint'),
          trailing: role == current
              ? const Icon(TmsIcons.check, color: DesignColor.purple)
              : const SizedBox.shrink(),
          onTap: () => Navigator.pop(sheet, role),
        ),
    ],
  ),
);

/// Someone's role, which opens the list of roles when it can change.
class RoleChip extends StatelessWidget {
  const RoleChip(this.role, {super.key, required this.mode, this.onChanged});
  final String role, mode;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TmsChip(
    label: roleName(context, role),
    compact: true,
    trailingIcon: onChanged == null ? null : TmsIcons.chevronDown,
    onTap: onChanged == null
        ? null
        : () async {
            final to = await pickProjectRole(
              context,
              mode: mode,
              current: role,
            );
            if (to != null && to != role) onChanged!(to);
          },
  );
}

/// What each role a level offers can do.
class RoleGuide extends StatelessWidget {
  const RoleGuide(this.mode, {super.key});
  final String mode;

  @override
  Widget build(BuildContext context) => DesignCard(
    padding: EdgeInsets.zero,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        title: Text(
          context.tr('project.people.guide'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final role in projectRolesFor(mode))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ProjectFact(
                  roleName(context, role),
                  context.tr('project.role.$role.hint'),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The project's colour.
class ColorPick extends StatelessWidget {
  const ColorPick({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (final (i, c) in {...projectColors, value}.indexed)
        Semantics(
          button: true,
          selected: c == value,
          label: context.tr(
            'project.edit.color_n',
            namedArgs: {'n': '${i + 1}'},
          ),
          child: InkResponse(
            onTap: () => onChanged(c),
            radius: 24,
            child: Container(
              width: 46,
              height: 46,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: c == value ? DesignColor.purple : Colors.transparent,
                  width: 2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: projectColor(c),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The whole workspace, or the project's team only.
class VisibilityField extends StatelessWidget {
  const VisibilityField({
    super.key,
    required this.confidential,
    required this.onChanged,
  });
  final bool confidential;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => TmsFormSection(
    label: context.tr('project.edit.visibility'),
    child: KitSegment<bool>(
      values: const [false, true],
      selected: confidential,
      label: (own) =>
          context.tr(own ? 'project.edit.team_only' : 'project.edit.everyone'),
      onChanged: onChanged,
    ),
  );
}

/// Invites people by email. [onInvite] answers with the addresses that
/// failed and why; they stay in the box to try again.
class InviteByEmail extends StatefulWidget {
  const InviteByEmail({super.key, required this.mode, required this.onInvite});
  final String mode;
  final Future<Map<String, String>> Function(List<String> emails, String role)
  onInvite;

  @override
  State<InviteByEmail> createState() => _InviteByEmailState();
}

class _InviteByEmailState extends State<InviteByEmail> {
  final _text = TextEditingController();
  String _role = 'member';
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final (:emails, :bad) = parseEmails(_text.text);
    if (emails.isEmpty || bad != null) {
      setState(
        () => _error = bad == null
            ? context.tr('project.inv.need')
            : context.tr('project.inv.bad', namedArgs: {'email': bad}),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final failed = await widget.onInvite(emails, _role);
    if (!mounted) return;
    _text.text = failed.keys.join(', ');
    setState(() {
      _busy = false;
      _error = failed.isEmpty
          ? null
          : [
              for (final MapEntry(:key, :value) in failed.entries)
                '$key: $value',
            ].join('\n');
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.item,
    children: [
      TmsTextField(
        label: context.tr('project.people.email'),
        hint: context.tr('project.inv.ph'),
        controller: _text,
        keyboardType: TextInputType.emailAddress,
        errorText: _error,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _send(),
      ),
      Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: RoleChip(
                _role,
                mode: widget.mode,
                onChanged: (role) => setState(() => _role = role),
              ),
            ),
          ),
          DesignButton(
            context.tr('project.inv.invite'),
            icon: TmsIcons.email,
            secondary: true,
            busy: _busy,
            onPressed: _send,
          ),
        ],
      ),
      DesignLabel(context.tr('project.inv.hint')),
    ],
  );
}
