import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../workspace/presentation/widgets/workspace_ui.dart';
import '../../domain/special_schedule_draft.dart';

class SpecialScheduleForm extends StatefulWidget {
  const SpecialScheduleForm({
    super.key,
    required this.onSave,
    required this.errorMessage,
    required this.dateKey,
    required this.leadKey,
    required this.noteKey,
    required this.busy,
    required this.ready,
    this.timeKey,
    this.venueKey,
    this.loadFeedback,
  });

  final Future<void> Function(SpecialScheduleDraft) onSave;
  final String Function(BuildContext, Object) errorMessage;
  final String dateKey, leadKey, noteKey;
  final String? timeKey, venueKey;
  final bool busy, ready;
  final Widget? loadFeedback;

  @override
  State<SpecialScheduleForm> createState() => _SpecialScheduleFormState();
}

class _SpecialScheduleFormState extends State<SpecialScheduleForm> {
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _owner = TextEditingController();
  final _note = TextEditingController();
  DateTime? _date;
  TimeOfDay? _time;
  Object? _error;

  String? get _clock {
    final value = _time;
    if (value == null) return null;
    return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _owner.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      await widget.onSave(
        SpecialScheduleDraft(
          title: _title.text,
          date: _date,
          time: _clock,
          venue: _venue.text,
          lead: _owner.text,
          note: _note.text,
        ),
      );
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.busy;

    Widget input(
      TextEditingController controller,
      String key, {
      int lines = 1,
    }) => TextField(
      controller: controller,
      enabled: !busy,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: context.tr(key)),
    );

    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?widget.loadFeedback,
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: DesignLabel(widget.errorMessage(context, error)),
          ),
        input(_title, 'common.title'),
        OutlinedButton.icon(
          icon: const Icon(TmsIcons.calendar),
          label: Text(
            _date == null
                ? context.tr(widget.dateKey)
                : DateFormat.yMMMd(context.locale.toString()).format(_date!),
          ),
          onPressed: busy
              ? null
              : () async {
                  final picked = await pickWorkspaceDate(context, _date);
                  if (mounted && picked != null) setState(() => _date = picked);
                },
        ),
        if (widget.timeKey case final key?)
          OutlinedButton.icon(
            icon: const Icon(TmsIcons.clock),
            label: Text(_time?.format(context) ?? context.tr(key)),
            onPressed: busy
                ? null
                : () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _time ?? TimeOfDay.now(),
                    );
                    if (mounted && picked != null) {
                      setState(() => _time = picked);
                    }
                  },
          ),
        if (widget.venueKey case final key?) input(_venue, key),
        input(_owner, widget.leadKey),
        input(_note, widget.noteKey, lines: 3),
        DesignButton(
          context.tr('workspaces.save'),
          onPressed: busy || !widget.ready ? null : _save,
        ),
      ],
    );
  }
}
