import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/chat_groups.dart';
import '../../application/chat_thread.dart';
import '../../domain/chat_models.dart';
import 'chat_widgets.dart' show chatErrorMessage;

/// "New group" or "Edit group". New groups also pick their first people.
Future<ChatGroupDraft?> showGroupForm(
  BuildContext context, {
  ChatGroup? group,
}) => designSheet<ChatGroupDraft>(
  context,
  title: context.tr(
    group == null ? 'chat.groups.new_group' : 'chat.groups.edit',
  ),
  builder: (_) => _GroupForm(group),
);

class _GroupForm extends StatefulWidget {
  const _GroupForm(this.group);
  final ChatGroup? group;
  @override
  State<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends State<_GroupForm> {
  late final _name = TextEditingController(text: widget.group?.name);
  late final _about = TextEditingController(text: widget.group?.description);
  late var _private = widget.group?.private ?? false;
  late var _memberChannels = widget.group?.allowMemberChannels ?? true;
  var _people = <ChatMember>[];
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String key) => context.tr('chat.groups.$key');
    final creating = widget.group == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: t('name'),
          hint: t('name_hint'),
          controller: _name,
          errorText: _error,
        ),
        TmsTextField(label: t('about'), controller: _about),
        DesignSection(
          children: [
            _Switch(
              title: t('private'),
              subtitle: t('private_body'),
              value: _private,
              onChanged: (v) => setState(() => _private = v),
            ),
            _Switch(
              title: t('member_channels'),
              subtitle: t('member_channels_body'),
              value: _memberChannels,
              onChanged: (v) => setState(() => _memberChannels = v),
            ),
          ],
        ),
        if (creating)
          _PeopleField(
            people: _people,
            onChanged: (p) => setState(() => _people = p),
          ),
        DesignButton(
          t(creating ? 'create' : 'save'),
          onPressed: () {
            final draft = (
              name: _name.text.trim(),
              description: _about.text.trim(),
              private: _private,
              allowMemberChannels: _memberChannels,
              memberIds: [for (final p in _people) p.id],
            );
            final error = chatGroupError(draft, creating: creating);
            if (error != null) {
              return setState(() => _error = context.tr(error));
            }
            Navigator.pop(context, draft);
          },
        ),
      ],
    );
  }
}

/// "New channel" in a group. Private channels pick their people.
Future<ChatChannelDraft?> showChannelForm(BuildContext context) =>
    designSheet<ChatChannelDraft>(
      context,
      title: context.tr('chat.groups.new_channel'),
      builder: (_) => const _ChannelForm(),
    );

class _ChannelForm extends StatefulWidget {
  const _ChannelForm();
  @override
  State<_ChannelForm> createState() => _ChannelFormState();
}

class _ChannelFormState extends State<_ChannelForm> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  var _private = false;
  var _people = <ChatMember>[];
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String key) => context.tr('chat.groups.$key');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: t('channel_name'),
          hint: t('channel_hint'),
          controller: _name,
          errorText: _error,
        ),
        TmsTextField(label: t('about'), controller: _about),
        DesignSection(
          children: [
            _Switch(
              title: t('private_channel'),
              subtitle: t('private_channel_body'),
              value: _private,
              onChanged: (v) => setState(() => _private = v),
            ),
          ],
        ),
        if (_private)
          _PeopleField(
            people: _people,
            onChanged: (p) => setState(() => _people = p),
          ),
        DesignButton(
          t('create'),
          onPressed: () {
            final draft = (
              name: _name.text.trim(),
              description: _about.text.trim(),
              private: _private,
              memberIds: [for (final p in _people) p.id],
            );
            final error = chatChannelError(draft);
            if (error != null) {
              return setState(() => _error = context.tr(error));
            }
            Navigator.pop(context, draft);
          },
        ),
      ],
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    value: value,
    onChanged: onChanged,
    activeThumbColor: DesignColor.purple,
    title: Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: DesignLabel(subtitle),
  );
}

/// The people picked so far, and a button to pick more.
class _PeopleField extends StatelessWidget {
  const _PeopleField({required this.people, required this.onChanged});
  final List<ChatMember> people;
  final ValueChanged<List<ChatMember>> onChanged;
  @override
  Widget build(BuildContext context) => DesignSection(
    children: [
      DesignTile(
        icon: TmsIcons.personAdd,
        title: people.isEmpty
            ? context.tr('chat.groups.add_people')
            : people.map((p) => p.name).join(', '),
        subtitle: people.isEmpty
            ? null
            : context.plural('chat.groups.people', people.length),
        onTap: () async {
          final picked = await showMemberPicker(context, chosen: people);
          if (picked != null) onChanged(picked);
        },
      ),
    ],
  );
}

/// Search the workspace's people and tick some. Returns the ticked people,
/// or null when cancelled. [exclude] holds user ids already in the group.
Future<List<ChatMember>?> showMemberPicker(
  BuildContext context, {
  List<ChatMember> chosen = const [],
  Set<String> exclude = const {},
}) => designSheet<List<ChatMember>>(
  context,
  title: context.tr('chat.groups.add_people'),
  builder: (_) => _MemberPicker(chosen: chosen, exclude: exclude),
);

class _MemberPicker extends ConsumerStatefulWidget {
  const _MemberPicker({required this.chosen, required this.exclude});
  final List<ChatMember> chosen;
  final Set<String> exclude;
  @override
  ConsumerState<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends ConsumerState<_MemberPicker> {
  final _search = TextEditingController();
  late final _ticked = {for (final p in widget.chosen) p.id: p};
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(chatMentionSuggestionsProvider(_query));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        KitInput(
          controller: _search,
          hint: context.tr('chat.groups.search_people'),
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        switch (found) {
          AsyncValue(value: final list?) => DesignSection(
            children: [
              for (final m in list)
                if (!widget.exclude.contains(m.id))
                  CheckboxListTile.adaptive(
                    value: _ticked.containsKey(m.id),
                    activeColor: DesignColor.purple,
                    title: Text(m.name),
                    subtitle: m.title.isEmpty ? null : DesignLabel(m.title),
                    onChanged: (v) => setState(
                      () =>
                          v == true ? _ticked[m.id] = m : _ticked.remove(m.id),
                    ),
                  ),
            ],
          ),
          AsyncValue(:final error?) => DesignLabel(
            chatErrorMessage(context, error),
          ),
          _ => const LinearProgressIndicator(),
        },
        DesignButton(
          context.plural('chat.groups.add_count', _ticked.length),
          onPressed: () => Navigator.pop(context, _ticked.values.toList()),
        ),
      ],
    );
  }
}
