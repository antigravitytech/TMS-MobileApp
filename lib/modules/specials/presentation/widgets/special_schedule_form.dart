import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_picker_box.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../domain/special_schedule_draft.dart';
import '../../../../shared/widgets/tms_date_box.dart';

/// The web's schedule dialog for a Space schedule module (committee
/// meetings, club sessions): what, when (today unless changed), an
/// optional time, where, who leads it and a note or agenda.
///
/// [copy] is the prefix holding `title`, `title_hint`, `lead`, `lead_hint`,
/// `note`, `note_hint`, `save` and `saved`; date, time and where come from
/// `specials.schedule`.
class SpecialScheduleForm extends StatefulWidget {
  const SpecialScheduleForm({
    super.key,
    required this.copy,
    required this.onSave,
    required this.errorMessage,
    required this.titleError,
    required this.busy,
    required this.ready,
    this.loadFeedback,
  });

  final String copy;
  final Future<void> Function(SpecialScheduleDraft) onSave;
  final String Function(BuildContext, Object) errorMessage;

  /// The save error that belongs under the title field.
  final Object titleError;
  final bool busy, ready;
  final Widget? loadFeedback;

  @override
  State<SpecialScheduleForm> createState() => _SpecialScheduleFormState();
}

class _SpecialScheduleFormState extends State<SpecialScheduleForm> {
  final _title = TextEditingController();
  final _where = TextEditingController();
  final _lead = TextEditingController();
  final _note = TextEditingController();
  DateTime? _date = DateUtils.dateOnly(DateTime.now());
  TimeOfDay? _time;
  Object? _error;

  @override
  void dispose() {
    _title.dispose();
    _where.dispose();
    _lead.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 17, minute: 0),
    );
    if (mounted && picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    String two(int n) => n.toString().padLeft(2, '0');
    try {
      await widget.onSave(
        SpecialScheduleDraft(
          title: _title.text,
          date: _date,
          time: switch (_time) {
            final time? => '${two(time.hour)}:${two(time.minute)}',
            null => null,
          },
          venue: _where.text,
          lead: _lead.text,
          note: _note.text,
        ),
      );
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        designToast(context, context.tr('${widget.copy}.saved'));
        Navigator.pop(context);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext c) {
    final ready = widget.ready && !widget.busy;
    String label(String key) => c.tr('${widget.copy}.$key');
    String shared(String key) => c.tr('specials.schedule.$key');
    Widget pair(Widget first, Widget second) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: DesignSpace.item,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
    return Column(
      spacing: DesignSpace.field,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?widget.loadFeedback,
        TmsTextField(
          label: label('title'),
          hint: label('title_hint'),
          controller: _title,
          enabled: ready,
          autofocus: true,
          markRequired: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          errorText: _error == widget.titleError
              ? widget.errorMessage(c, widget.titleError)
              : null,
        ),
        pair(
          TmsFormSection(
            label: shared('date'),
            child: TmsDateBox(
              value: _date,
              empty: shared('date_pick'),
              enabled: ready,
              onPicked: (day) => setState(() => _date = day),
            ),
          ),
          TmsFormSection(
            label: shared('time'),
            child: TmsPickerBox(
              icon: TmsIcons.clock,
              text: _time?.format(c) ?? shared('time_pick'),
              onTap: ready ? _pickTime : () {},
              onClear: _time == null || !ready
                  ? null
                  : () => setState(() => _time = null),
              clearLabel: shared('clear_time'),
            ),
          ),
        ),
        pair(
          TmsTextField(
            label: shared('where'),
            hint: shared('where_hint'),
            controller: _where,
            enabled: ready,
            textCapitalization: TextCapitalization.sentences,
          ),
          TmsTextField(
            label: label('lead'),
            hint: label('lead_hint'),
            controller: _lead,
            enabled: ready,
            textCapitalization: TextCapitalization.words,
          ),
        ),
        TmsTextField(
          label: label('note'),
          hint: label('note_hint'),
          controller: _note,
          enabled: ready,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (_error case final error? when error != widget.titleError)
          Semantics(
            liveRegion: true,
            child: Text(
              widget.errorMessage(c, error),
              style: const TextStyle(color: DesignColor.red),
            ),
          ),
        TmsButton(
          label: label('save'),
          busy: widget.busy,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}
