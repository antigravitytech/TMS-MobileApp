import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_dropdown_field.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/account_action_form.dart'
    show accountErrorMessage;
import '../application/polls_controller.dart';
import '../domain/poll.dart';

/// "New poll", as on the web: a question, two to ten options, whether
/// people may pick more than one, an optional chat to post it in and an
/// optional closing date.
Future<void> showNewPollSheet(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('polls.new'),
      builder: (_) => _NewPollForm(workspaceId: workspaceId),
    );

class _NewPollForm extends ConsumerStatefulWidget {
  const _NewPollForm({required this.workspaceId});
  final String workspaceId;

  @override
  ConsumerState<_NewPollForm> createState() => _NewPollFormState();
}

class _NewPollFormState extends ConsumerState<_NewPollForm> {
  static const _maxOptions = 10;
  final _question = TextEditingController();
  final _options = [TextEditingController(), TextEditingController()];
  bool _multiple = false, _saving = false;
  String? _room;
  DateTime? _closesOn;
  PollInputError? _error;

  @override
  void dispose() {
    _question.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: _closesOn ?? today.add(const Duration(days: 7)),
      firstDate: today,
      lastDate: DateTime(today.year + 2),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null && mounted) setState(() => _closesOn = day);
  }

  Future<void> _save(List<PollRoom> rooms) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final poll = await ref
          .read(pollsProvider(widget.workspaceId).notifier)
          .create((
            question: _question.text,
            options: [for (final o in _options) o.text],
            multiple: _multiple,
            conversationId: _room,
            closesOn: _closesOn,
          ));
      if (!mounted) return;
      final room = rooms.where((r) => r.id == _room).firstOrNull;
      designToast(
        context,
        room == null
            ? context.tr('polls.created')
            : context.tr(
                'polls.created_in',
                namedArgs: {'chat': poll.chat.isEmpty ? room.name : poll.chat},
              ),
      );
      Navigator.pop(context);
    } on PollInputError catch (error) {
      if (mounted) setState(() => _error = error);
    } on Exception catch (error) {
      if (mounted) {
        designToast(
          context,
          error is AccountFailure
              ? accountErrorMessage(context, error)
              : context.tr('workspaces.try_again'),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final rooms = ref.watch(pollRoomsProvider).value ?? const <PollRoom>[];
    final closes = _closesOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignLabel(c.tr('polls.chat_hint')),
        TmsTextField(
          label: c.tr('polls.question'),
          hint: c.tr('polls.question_hint'),
          controller: _question,
          autofocus: true,
          markRequired: true,
          textInputAction: TextInputAction.next,
          errorText: _error == PollInputError.question
              ? c.tr('polls.question_required')
              : null,
        ),
        TmsFormSection(
          label: c.tr('polls.options'),
          helper: _error == PollInputError.options
              ? c.tr('polls.options_required')
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.label,
            children: [
              for (final (i, option) in _options.indexed)
                Row(
                  key: ObjectKey(option),
                  spacing: 8,
                  children: [
                    Icon(
                      _multiple ? TmsIcons.square : TmsIcons.circle,
                      size: 18,
                      color: c.muted,
                    ),
                    Expanded(
                      child: TmsTextField(
                        label: c.tr(
                          'polls.option',
                          namedArgs: {'n': '${i + 1}'},
                        ),
                        hideLabel: true,
                        hint: c.tr(
                          'polls.option',
                          namedArgs: {'n': '${i + 1}'},
                        ),
                        controller: option,
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                    if (_options.length > 2)
                      IconButton(
                        tooltip: c.tr('polls.remove_option'),
                        icon: const Icon(TmsIcons.close, size: 16),
                        onPressed: () =>
                            setState(() => _options.removeAt(i).dispose()),
                      ),
                  ],
                ),
              if (_options.length < _maxOptions)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _options.add(TextEditingController())),
                    icon: const Icon(TmsIcons.add, size: 16),
                    label: Text(c.tr('polls.add_option')),
                  ),
                ),
            ],
          ),
        ),
        SwitchListTile.adaptive(
          value: _multiple,
          contentPadding: EdgeInsets.zero,
          title: Text(c.tr('polls.multiple')),
          onChanged: (on) => setState(() => _multiple = on),
        ),
        // As on the web: a dropdown of the workspace's groups and channels,
        // led by "Don't post in a chat" (an empty id).
        TmsDropdownField<String>(
          label: c.tr('polls.share_to'),
          value: rooms.any((r) => r.id == _room) ? _room! : '',
          options: ['', for (final room in rooms) room.id],
          format: (id) => switch (rooms.where((r) => r.id == id).firstOrNull) {
            null => c.tr('polls.no_chat'),
            final room => room.channel ? '# ${room.name}' : room.name,
          },
          onChanged: (id) => setState(() => _room = id.isEmpty ? null : id),
        ),
        TmsFormSection(
          label: c.tr('polls.closes'),
          helper: closes == null ? c.tr('polls.no_close') : null,
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: TmsPickerBox(
                  icon: TmsIcons.calendar,
                  text: closes == null
                      ? c.tr('polls.pick_date')
                      : DateFormat.yMMMd(c.locale.toString()).format(closes),
                  onTap: _pickDate,
                ),
              ),
              if (closes != null)
                IconButton(
                  tooltip: c.tr('polls.clear_date'),
                  icon: const Icon(TmsIcons.close, size: 16),
                  onPressed: () => setState(() => _closesOn = null),
                ),
            ],
          ),
        ),
        TmsButton(
          label: c.tr('polls.create'),
          busy: _saving,
          onPressed: () => _save(rooms),
        ),
      ],
    );
  }
}
