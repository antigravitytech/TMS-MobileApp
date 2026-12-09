import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/domain/account.dart';
import '../../../authentication/presentation/widgets/account_action_form.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../../home/data/live_space_projection.dart' show dashboardKobo;
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_controller.dart';
import '../../application/event_vendor_board.dart';
import 'event_vendors.dart';

part 'event_vendor_forms.dart';
part 'event_vendor_payment_form.dart';

class LiveEventVendorBoard extends ConsumerWidget {
  const LiveEventVendorBoard({super.key, required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = eventVendorBoardProvider(workspaceId);
    final snapshot = ref.watch(provider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _loadFeedback(context, error, () => ref.invalidate(provider)),
        ],
      ),
      data: (state) {
        final busy = state.saving || snapshot.isLoading;
        return RefreshIndicator(
          onRefresh: () => busy
              ? Future.value()
              : ref
                    .refresh(provider.future)
                    .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
          child: EventVendors(
            view: EventView(
              state.snapshot.workspace,
              DateTime.now(),
              live: true,
            ),
            busy: busy,
            onAdd: () => _showVendorForm(context, workspaceId),
            onEdit: (vendor) => _showVendorForm(context, workspaceId, vendor),
            onPay: (vendor) => designSheet<void>(
              context,
              title: context.tr('specials.record_payment'),
              builder: (_) =>
                  _VendorPaymentForm(workspaceId: workspaceId, vendor: vendor),
            ),
          ),
        );
      },
    );
  }
}

Widget _loadFeedback(BuildContext context, Object error, VoidCallback retry) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesignLabel(_errorMessage(context, error)),
        OutlinedButton(
          onPressed: retry,
          child: Text(context.tr('workspaces.try_again')),
        ),
      ],
    );

String _errorMessage(BuildContext context, Object error) => switch (error) {
  EventVendorError.name => context.tr('event.live.vendor_name_required'),
  EventVendorError.quote => context.tr('event.live.vendor_quote_invalid'),
  EventVendorError.time => context.tr('church.live.time_invalid'),
  EventVendorError.rating => context.tr('event.live.vendor_rating_invalid'),
  EventVendorError.option => context.tr('event.live.vendor_option_invalid'),
  EventVendorError.payment => context.tr('event.live.vendor_payment_invalid'),
  EventVendorError.changed => context.tr('event.live.changed'),
  AccountFailure() => accountErrorMessage(context, error),
  _ => context.tr('workspaces.try_again'),
};

String _money(BuildContext context, int kobo) => NumberFormat.currency(
  locale: context.locale.toString(),
  symbol: '₦',
  decimalDigits: kobo % 100 == 0 ? 0 : 2,
).format(kobo / 100);
