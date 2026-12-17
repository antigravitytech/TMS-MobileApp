import 'project_ui.dart';

/// A box that saves when it's left or submitted, if what's in it changed.
/// An empty one goes back to what it was, unless [mayBeEmpty].
class SavedField extends StatefulWidget {
  const SavedField({
    super.key,
    required this.label,
    required this.value,
    required this.onSave,
    this.hint,
    this.mayBeEmpty = false,
    this.number = false,
    this.hideLabel = false,
    this.maxLength,
  });
  final String label, value;
  final String? hint;
  final bool mayBeEmpty, number, hideLabel;
  final int? maxLength;
  final ValueChanged<String> onSave;

  @override
  State<SavedField> createState() => _SavedFieldState();
}

class _SavedFieldState extends State<SavedField> {
  late final _text = TextEditingController(text: widget.value);
  late final _focus = FocusNode()..addListener(_left);

  @override
  void didUpdateWidget(SavedField old) {
    super.didUpdateWidget(old);
    // Someone else's change, or ours coming back.
    if (old.value != widget.value && !_focus.hasFocus) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _left() {
    if (!_focus.hasFocus) _save();
  }

  void _save() {
    final text = _text.text.trim();
    if (text == widget.value) return;
    if (text.isEmpty && !widget.mayBeEmpty) {
      _text.text = widget.value;
      return;
    }
    widget.onSave(text);
  }

  @override
  Widget build(BuildContext context) => TmsTextField(
    label: widget.label,
    hint: widget.hint,
    hideLabel: widget.hideLabel,
    controller: _text,
    focusNode: _focus,
    fillColor: context.background,
    maxLength: widget.maxLength,
    keyboardType: widget.number ? TextInputType.number : null,
    onSubmitted: (_) => _focus.unfocus(),
  );
}
