import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/kit/qr_painter.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../authentication/domain/account.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/public_pass_controller.dart';
import '../../../core/config/environment.dart';

class PublicPassScreen extends ConsumerWidget {
  const PublicPassScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = context.routeData.params.getString('code', '');
    final provider = publicPassProvider(code);
    final state = ref.watch(provider);
    String errorText(Object error) =>
        error is AccountFailure && error.detail != null
        ? error.detail!
        : taskErrorMessage(context, error);
    return DesignPage(
      title: context.tr('visitors.public.title'),
      children: [
        if (state.value case final pass?) ...[
          Text(
            pass.organization,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text([pass.guest, pass.desk, ?pass.host].join(' · ')),
          Text(context.tr('visitors.desk.status.${pass.status}')),
          if (pass.holdUntil case final time? when pass.status == 'on_hold')
            Text(DateFormat.jm(context.locale.toString()).format(time)),
          if (pass.reply case final reply?) Text(reply),
          if (pass.directions case final directions?
              when directions != pass.reply)
            Text(directions),
          if (const {
            'expected',
            'waiting',
            'on_hold',
            'hold_over',
          }.contains(pass.status)) ...[
            Center(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(14),
                child: CustomPaint(
                  size: const Size.square(160),
                  painter: QrPainter(
                    ref
                        .watch(environmentProvider)
                        .passLink(pass.code)
                        .toString(),
                  ),
                ),
              ),
            ),
            Center(child: SelectableText(pass.code)),
          ],
          if ((pass.status == 'expected' &&
                  DateUtils.isSameDay(pass.validOn, DateTime.now())) ||
              const {'admitted', 'inside'}.contains(pass.status))
            TmsButton(
              label: context.tr(
                pass.status == 'expected'
                    ? 'visitors.public.arrive'
                    : 'visitors.public.leave',
              ),
              onPressed: () async {
                try {
                  await ref
                      .read(provider.notifier)
                      .act(pass.status == 'expected' ? 'arrive' : 'leave');
                } catch (error) {
                  if (context.mounted) designToast(context, errorText(error));
                }
              },
            ),
        ] else if (state.hasError)
          Text(errorText(state.error!))
        else
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
