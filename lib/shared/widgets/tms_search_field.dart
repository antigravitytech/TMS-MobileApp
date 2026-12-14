import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';
import '../design/tms_icons.dart';

/// An in-list search box: a filled, rounded field with a search icon and a
/// clear button once something is typed. Filters as you type through
/// [onChanged].
class TmsSearchField extends StatefulWidget {
  const TmsSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.initialValue = '',
    this.clearLabel,
  });

  final String hint, initialValue;
  final ValueChanged<String> onChanged;

  /// Tooltip for the clear button.
  final String? clearLabel;

  @override
  State<TmsSearchField> createState() => _TmsSearchFieldState();
}

class _TmsSearchFieldState extends State<TmsSearchField> {
  late final _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: _controller,
      onChanged: (text) {
        setState(() {});
        widget.onChanged(text);
      },
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(TmsIcons.search, size: 20),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: widget.clearLabel,
                icon: const Icon(TmsIcons.close, size: 16),
                onPressed: () {
                  _controller.clear();
                  setState(() {});
                  widget.onChanged('');
                },
              ),
        filled: true,
        fillColor: context.panel,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: border(context.outline),
        enabledBorder: border(context.outline),
        focusedBorder: border(DesignColor.purple),
      ),
    );
  }
}
