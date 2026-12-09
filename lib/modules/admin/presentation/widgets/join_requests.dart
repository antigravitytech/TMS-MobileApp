import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../authentication/domain/account.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/onboarding_controller.dart';
import '../../domain/admin.dart';
import 'admin_ui.dart';

/// People who asked to join with the signup link, to approve or reject.
class JoinRequests extends ConsumerWidget {
  const JoinRequests({super.key});

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    JoinRequest r,
    bool approve,
  ) async {
    if (!approve &&
        !await showTmsConfirmDialog(
          context,
          title: context.tr('admin.requests.reject_title'),
          message: context.tr('admin.requests.reject_body'),
          confirmLabel: context.tr('admin.requests.reject'),
          icon: TmsIcons.close,
          destructive: true,
        )) {
      return;
    }
    if (!context.mounted) return;
    final toast = approve
        ? context.tr(
            'admin.requests.approved',
            namedArgs: {'name': r.name.split(' ').first},
          )
        : context.tr('admin.requests.rejected');
    try {
      await ref.read(joinRequestsProvider.notifier).answer(r, approve: approve);
      if (context.mounted) designToast(context, toast);
    } catch (error) {
      if (!context.mounted) return;
      designToast(
        context,
        error is AccountFailure && error.detail != null
            ? error.detail!
            : taskErrorMessage(context, error),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(joinRequestsProvider);
    final requests = async.value;
    if (requests == null && !async.hasError) return const AdminLoading();
    if (requests == null) {
      return AdminError(
        message: taskErrorMessage(context, async.error),
        onRetry: () => ref.invalidate(joinRequestsProvider),
      );
    }
    if (requests.isEmpty) {
      return DesignEmpty(
        context.tr('common.nothing_here'),
        context.tr('admin.requests.empty'),
        icon: TmsIcons.addPerson,
      );
    }
    return Column(
      spacing: 10,
      children: [
        for (final r in requests)
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    DesignAvatar(
                      kitPerson(r.name).$1,
                      color: kitPerson(r.name).$2,
                      size: 42,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            r.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          DesignLabel(
                            [
                              r.email,
                              if (r.jobTitle.isNotEmpty) r.jobTitle,
                            ].join(' · '),
                          ),
                          Text(
                            r.verified
                                ? context.tr('admin.requests.request')
                                : context.tr('admin.requests.waiting_verify'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: r.verified
                                  ? DesignColor.teal
                                  : DesignColor.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: KitMiniButton(
                        context.tr('admin.requests.approve'),
                        primary: true,
                        onPressed: r.verified
                            ? () => _answer(context, ref, r, true)
                            : null,
                      ),
                    ),
                    Expanded(
                      child: KitMiniButton(
                        context.tr('admin.requests.reject'),
                        onPressed: () => _answer(context, ref, r, false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
