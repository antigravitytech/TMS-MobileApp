import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/setup_controls.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../application/report_log.dart';
import '../../data/live_home_repository.dart' show ReportFile;
import 'report_log_sheet.dart' show reportError;

/// One routine question: a text box (with an inline Image action), a number,
/// a choice of options or a 1–5 rating.
class ReportFieldInput extends StatefulWidget {
  const ReportFieldInput({
    super.key,
    required this.field,
    required this.value,
    required this.enabled,
    required this.onChanged,
    required this.onImage,
    this.error,
  });

  final ReportField field;
  final String value;
  final bool enabled;
  final String? error;
  final ValueChanged<String> onChanged;
  final Future<ReportFile?> Function() onImage;

  @override
  State<ReportFieldInput> createState() => _ReportFieldInputState();
}

class _ReportFieldInputState extends State<ReportFieldInput> {
  late final _text = TextEditingController(text: widget.value);
  bool _adding = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Uploads an image and places `![name](url)` at the cursor.
  Future<void> _addImage() async {
    setState(() => _adding = true);
    try {
      final image = await widget.onImage();
      if (image == null || !mounted) return;
      final selection = _text.selection;
      final at = selection.isValid ? selection.start : _text.text.length;
      final end = selection.isValid ? selection.end : at;
      final before = _text.text.substring(0, at);
      final gap = before.isEmpty || before.endsWith('\n') ? '' : '\n';
      final markdown = '$gap![${image.name}](${image.url})\n';
      _text.value = TextEditingValue(
        text: _text.text.replaceRange(at, end, markdown),
        selection: TextSelection.collapsed(offset: at + markdown.length),
      );
      widget.onChanged(_text.text);
    } catch (error) {
      if (mounted) designToast(context, reportError(context, error));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    return switch (field.type) {
      ReportFieldType.long || ReportFieldType.short => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          TmsTextField(
            label: field.label,
            markRequired: field.required,
            controller: _text,
            hint: context.tr('report_log.hint'),
            enabled: widget.enabled,
            errorText: widget.error,
            fillColor: context.background,
            minLines: field.type == ReportFieldType.long ? 3 : 1,
            maxLines: field.type == ReportFieldType.long ? 8 : 3,
            keyboardType: TextInputType.multiline,
            onChanged: widget.onChanged,
          ),
          TextButton.icon(
            onPressed: widget.enabled && !_adding ? _addImage : null,
            icon: _adding
                ? const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(TmsIcons.image, size: 16),
            label: Text(context.tr('report_log.image')),
            style: TextButton.styleFrom(
              foregroundColor: context.muted,
              visualDensity: VisualDensity.compact,
              textStyle: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
      ReportFieldType.number => TmsTextField(
        label: field.label,
        markRequired: field.required,
        controller: _text,
        enabled: widget.enabled,
        errorText: widget.error,
        fillColor: context.background,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: widget.onChanged,
      ),
      ReportFieldType.choice => _Labelled(
        field: field,
        error: widget.error,
        child: Wrap(
          spacing: DesignSpace.label,
          runSpacing: DesignSpace.label,
          children: [
            for (final option in field.options)
              TmsChip(
                label: option,
                selected: widget.value == option,
                onTap: widget.enabled ? () => widget.onChanged(option) : null,
              ),
          ],
        ),
      ),
      ReportFieldType.rating => _Labelled(
        field: field,
        error: widget.error,
        child: Row(
          spacing: DesignSpace.label,
          children: [
            for (var n = 1; n <= 5; n++)
              _RatingBox(
                n: n,
                selected: widget.value == '$n',
                onTap: widget.enabled ? () => widget.onChanged('$n') : null,
              ),
          ],
        ),
      ),
    };
  }
}

/// The field's label (with a required mark), its control and any error.
class _Labelled extends StatelessWidget {
  const _Labelled({required this.field, required this.child, this.error});

  final ReportField field;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final danger = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: DesignSpace.label,
      children: [
        Text.rich(
          TextSpan(
            text: field.label,
            children: [
              if (field.required)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: danger),
                ),
            ],
          ),
          style: setupLabel(context),
        ),
        child,
        if (error != null)
          Text(error!, style: TextStyle(color: danger, fontSize: 12)),
      ],
    );
  }
}

class _RatingBox extends StatelessWidget {
  const _RatingBox({required this.n, required this.selected, this.onTap});

  final int n;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: context.tr('report_log.of_five', namedArgs: {'n': '$n'}),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: DesignMotion.fast,
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? DesignColor.purple.withValues(alpha: .14)
              : context.background,
          border: Border.all(
            color: selected ? DesignColor.purple : context.outline,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ExcludeSemantics(
          child: Text(
            '$n',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: selected ? context.lavender : context.muted,
            ),
          ),
        ),
      ),
    ),
  );
}
