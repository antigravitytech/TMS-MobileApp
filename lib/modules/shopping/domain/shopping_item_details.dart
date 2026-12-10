import '../../workspace/domain/local_workspace.dart';

enum ShoppingInputError implements Exception { invalidQuantity }

class ShoppingItemDetails {
  const ShoppingItemDetails({
    this.quantity,
    this.category = '',
    this.note = '',
  });

  factory ShoppingItemDetails.fromInput(String quantity, String category) {
    final input = quantity.trim();
    final count = input.isEmpty ? null : int.tryParse(input, radix: 10);
    if (input.isNotEmpty && (count == null || count <= 0)) {
      throw ShoppingInputError.invalidQuantity;
    }
    return ShoppingItemDetails(quantity: count, category: category.trim());
  }

  final int? quantity;
  final String category;

  /// Free text shown under the item, sent to the backend as `note`.
  final String note;

  ShoppingItemDetails withNote(String value) =>
      ShoppingItemDetails(quantity: quantity, category: category, note: value);
}

extension ShoppingRecordDetails on WorkspaceRecord {
  int? get shoppingQuantity => int.tryParse(fields['quantity'] ?? '');
}
