part of '../conversation_screen.dart';

/// "New poll": members vote right in the chat.
Future<ChatPollDraft?> _showChatPollSheet(BuildContext context) =>
    designSheet<ChatPollDraft>(
      context,
      title: context.tr('chat.new_poll'),
      builder: (_) => const _ChatPollForm(),
    );

class _ChatPollForm extends StatefulWidget {
  const _ChatPollForm();
  @override
  State<_ChatPollForm> createState() => _ChatPollFormState();
}

class _ChatPollFormState extends State<_ChatPollForm> {
  static const maxOptions = 10;
  final question = TextEditingController();
  final options = [TextEditingController(), TextEditingController()];
  bool multiple = false;
  DateTime? closesOn;

  @override
  void dispose() {
    question.dispose();
    for (final o in options) {
      o.dispose();
    }
    super.dispose();
  }

  List<String> get filled => [
    for (final o in options)
      if (o.text.trim().isNotEmpty) o.text.trim(),
  ];

  bool get valid => question.text.trim().isNotEmpty && filled.length >= 2;

  Future<void> pickDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: closesOn ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      switchToInputEntryModeIcon: const Icon(TmsIcons.keyboard),
      switchToCalendarEntryModeIcon: const Icon(TmsIcons.calendar),
    );
    if (day != null && mounted) setState(() => closesOn = day);
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignLabel(context.tr('chat.poll_hint')),
        DesignField(
          label: context.tr('chat.question'),
          hint: context.tr('chat.what_should_we_decide'),
          controller: question,
          autofocus: true,
          onChanged: changed,
        ),
        for (final (i, option) in options.indexed)
          Row(
            spacing: 8,
            children: [
              Icon(
                multiple ? TmsIcons.checkSquare : TmsIcons.checkCircle,
                size: 18,
                color: context.muted,
              ),
              Expanded(
                child: DesignField(
                  label: context.tr(
                    'chat.option_number',
                    namedArgs: {'number': '${i + 1}'},
                  ),
                  controller: option,
                  onChanged: changed,
                ),
              ),
              if (options.length > 2)
                IconButton(
                  tooltip: context.tr('chat.remove_option'),
                  icon: const Icon(TmsIcons.close, size: 16),
                  onPressed: () =>
                      setState(() => options.removeAt(i).dispose()),
                ),
            ],
          ),
        if (options.length < maxOptions)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => options.add(TextEditingController())),
              icon: const Icon(TmsIcons.add, size: 16),
              label: Text(context.tr('chat.add_option')),
            ),
          ),
        CheckboxListTile(
          value: multiple,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(context.tr('chat.pick_more_than_one')),
          onChanged: (v) => setState(() => multiple = v ?? false),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: pickDate,
          child: InputDecorator(
            decoration:
                _chatFieldDecoration(
                  context,
                  context.tr('chat.closes_on'),
                ).copyWith(
                  helperText: closesOn == null
                      ? context.tr('chat.stays_open')
                      : null,
                  suffixIcon: closesOn == null
                      ? const Icon(TmsIcons.calendar, size: 18)
                      : IconButton(
                          tooltip: context.tr('chat.clear_close_date'),
                          icon: const Icon(TmsIcons.close, size: 16),
                          onPressed: () => setState(() => closesOn = null),
                        ),
                ),
            child: Text(
              closesOn == null
                  ? context.tr('chat.no_close_date')
                  : DateFormat.yMMMd(
                      context.locale.toString(),
                    ).format(closesOn!),
            ),
          ),
        ),
        DesignButton(
          context.tr('chat.create_poll'),
          onPressed: valid
              ? () => Navigator.pop<ChatPollDraft>(context, (
                  question: question.text.trim(),
                  options: filled,
                  multiple: multiple,
                  closesOn: closesOn,
                ))
              : null,
        ),
      ],
    );
  }
}
