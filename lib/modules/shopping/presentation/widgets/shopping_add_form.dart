import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../domain/shopping_item_details.dart';
import 'shopping_widgets.dart';

class ShoppingAddForm extends StatelessWidget {
  const ShoppingAddForm({
    super.key,
    required this.controller,
    required this.details,
    required this.onDetails,
    required this.onAdd,
  });
  final TextEditingController controller;
  final ShoppingItemDetails details;
  final VoidCallback onDetails;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      _input(c),
      if (details.quantity != null || details.category.isNotEmpty)
        DesignLabel(shoppingMetadata(c, details.quantity, details.category)),
    ],
  );

  Widget _input(BuildContext c) => Container(
    padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
    decoration: BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.outline),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      spacing: 8,
      children: [
        Icon(TmsIcons.add, size: 20, color: c.muted),
        Expanded(
          child: Semantics(
            label: c.tr('shopping.new_item'),
            textField: true,
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onAdd?.call(),
              textInputAction: TextInputAction.done,
              style: const TextStyle(fontSize: 15.5),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: c.tr('shopping.placeholder'),
                hintStyle: TextStyle(color: c.muted),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: c.tr('shopping.item_details'),
          onPressed: onDetails,
          icon: const Icon(TmsIcons.edit, size: 18),
          visualDensity: VisualDensity.compact,
        ),
        SizedBox(
          height: 36,
          child: FilledButton(
            onPressed: onAdd,
            style: FilledButton.styleFrom(
              backgroundColor: DesignColor.purple,
              foregroundColor: DesignColor.ink,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              c.tr('shopping.add'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<ShoppingItemDetails?> editShoppingItemDetails(
  BuildContext context,
  ShoppingItemDetails initial,
) => designSheet<ShoppingItemDetails>(
  context,
  title: context.tr('shopping.item_details'),
  builder: (_) => _ItemDetailsForm(initial: initial),
);

class _ItemDetailsForm extends StatefulWidget {
  const _ItemDetailsForm({required this.initial});
  final ShoppingItemDetails initial;

  @override
  State<_ItemDetailsForm> createState() => _ItemDetailsFormState();
}

class _ItemDetailsFormState extends State<_ItemDetailsForm> {
  late String quantity = widget.initial.quantity?.toString() ?? '';
  late String category = widget.initial.category;
  bool invalidQuantity = false;

  void save() {
    try {
      Navigator.pop(context, ShoppingItemDetails.fromInput(quantity, category));
    } on ShoppingInputError {
      setState(() => invalidQuantity = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      DesignField(
        label: context.tr('shopping.quantity'),
        initialValue: quantity,
        keyboardType: TextInputType.number,
        onChanged: (value) {
          quantity = value;
          if (invalidQuantity) setState(() => invalidQuantity = false);
        },
      ),
      if (invalidQuantity) DesignLabel(context.tr('shopping.invalid_quantity')),
      DesignField(
        label: context.tr('shopping.category'),
        initialValue: category,
        onChanged: (value) => category = value,
      ),
      DesignButton(context.tr('workspaces.save'), onPressed: save),
    ],
  );
}
