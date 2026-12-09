import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../bills/presentation/widgets/bills_widgets.dart' show naira;
import '../../../workspace/application/workspace_preview.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../../shared/kit/kit_controls.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../application/church_controller.dart';

part 'church_giving_sheet.dart';

/// Saves a gift: fund, the typed amount, method and whether it's anonymous.
/// Returns null when saved, otherwise the message to show.
typedef GiftSaver =
    Future<String?> Function(
      WorkspaceRecord fund,
      String amount,
      String method,
      bool anonymous,
    );

class ChurchGiving extends StatelessWidget {
  const ChurchGiving({
    super.key,
    required this.view,
    this.actions,
    this.saveGift,
    this.footer,
  });
  final ChurchView view;

  /// Preview changes; live screens pass [saveGift] instead.
  final ChurchController? actions;
  final GiftSaver? saveGift;

  /// Shown after the gifts, for example pledges and fund management.
  final Widget? footer;
  @override
  Widget build(BuildContext c) {
    Widget eyebrow(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
      child: Text(
        c.tr(key).toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: c.muted,
        ),
      ),
    );
    if (view.funds.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
        children: const [SpecialEmpty('giving')],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        DesignEntrance(
          child: Row(
            spacing: 8,
            children: [
              for (final (value, label) in [
                (view.givingTotal, 'church.this_month'),
                (view.givingOf('tithes'), 'church.tithes'),
                (view.givingOf('offerings'), 'church.offerings'),
              ])
                Expanded(
                  child: KitCard(
                    radius: 20,
                    padding: const EdgeInsets.all(14),
                    child: SizedBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label == 'church.this_month'
                                  ? naira(c, value)
                                  : specialMoney(c, value),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            c.tr(label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        eyebrow('church.funds'),
        for (final (i, f) in view.targetFunds.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DesignEntrance(
              order: i + 1,
              child: KitCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            f.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${(f.paid * 100 / f.amount).round().clamp(1, 999)}%',
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                    if (f.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        f.notes,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                    const SizedBox(height: 10),
                    KitBar(
                      value: (f.paid / f.amount).clamp(.02, 1),
                      color: const Color(0xff2bb3a3),
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        text: naira(c, f.paid),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        children: [
                          TextSpan(
                            text: c.tr(
                              'church.of_target',
                              namedArgs: {'target': naira(c, f.amount)},
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w400,
                              color: c.muted,
                            ),
                          ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        eyebrow('church.recent_giving'),
        KitList(
          children: [
            for (final (fund, gift) in view.recentGifts)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  spacing: 12,
                  children: [
                    DesignAvatar(
                      gift.name.isEmpty ? 'AN' : kitPerson(gift.name).$1,
                      size: 36,
                      color: gift.name.isEmpty
                          ? KitColor.avatar(8)
                          : kitPerson(gift.name).$2,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            gift.name.isEmpty
                                ? c.tr('church.anonymous')
                                : gift.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${fund.title} · ${c.tr('church.methods.${gift.method}')}',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      naira(c, gift.amount),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DesignButton(
          c.tr('church.record_giving'),
          onPressed: () => showGivingSheet(c, view, actions, saveGift),
        ),
        ?footer,
      ],
    );
  }
}
