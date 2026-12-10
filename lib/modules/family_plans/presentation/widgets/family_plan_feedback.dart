import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_response.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../domain/family_plan.dart';

String familyPlanError(BuildContext context, Object error) =>
    context.tr(switch (error) {
      PlanNeedsReviewer() => 'family_plans.needs_reviewer',
      AccountFailure(type: NetworkFailureType.forbidden) =>
        'family_plans.forbidden',
      _ => 'family_plans.save_error',
    });

class FamilyPlanNotice extends StatelessWidget {
  const FamilyPlanNotice({
    super.key,
    required this.message,
    required this.label,
    this.onPressed,
  });

  final String message, label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.panel,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.outline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message),
        const SizedBox(height: 12),
        DesignButton(label, onPressed: onPressed),
      ],
    ),
  );
}

String familyPlanInitials(String name, {required bool isLive}) {
  if (!isLive) {
    return switch (name) {
      'Ada' => 'AI',
      'Bisi' => 'BO',
      'Funmi' => 'FI',
      'Ibrahim' => 'IM',
      'Kwame' => 'KM',
      'Sule' => 'SG',
      _ => 'TI',
    };
  }
  return name
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
}
