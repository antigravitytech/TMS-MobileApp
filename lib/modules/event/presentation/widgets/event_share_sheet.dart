import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/environment.dart';
import '../../../../core/services/browser_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../home/data/live_dashboard_data.dart';
import '../../application/event_space.dart';
import 'event_details_form.dart' show eventErrorMessage;

/// Opens the event's guest page in the browser.
Future<void> openEventGuestPage(BuildContext context, String shareToken) async {
  final link = _guestLink(
    ProviderScope.containerOf(context, listen: false).read(environmentProvider),
    shareToken,
  );
  if (link == null) {
    designToast(context, context.tr('event.live.no_link'));
    return;
  }
  if (!await BrowserService.open(link) && context.mounted) {
    designToast(context, context.tr('workspaces.try_again'));
  }
}

/// The guest page's web address, or null without a share token or a web
/// origin to build it on.
Uri? _guestLink(AppEnvironment environment, String shareToken) {
  if (shareToken.isEmpty) return null;
  final link = environment.eventLink(shareToken);
  return link.hasScheme ? link : null;
}

/// The web's share dialog: the guest link to copy, send on WhatsApp or
/// open, and whether guests can still RSVP.
Future<void> showEventShareSheet(BuildContext context, String workspaceId) =>
    designSheet<void>(
      context,
      title: context.tr('event.live.share_title'),
      builder: (_) => _ShareSheet(workspaceId: workspaceId),
    );

class _ShareSheet extends ConsumerWidget {
  const _ShareSheet({required this.workspaceId});

  final String workspaceId;

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final provider = eventSpaceProvider(workspaceId);
    final snapshot = ref.watch(provider);
    final state = snapshot.value;
    if (state == null) {
      return snapshot.hasError
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.item,
              children: [
                DesignLabel(eventErrorMessage(c, snapshot.error!)),
                TmsButton(
                  label: c.tr('workspaces.try_again'),
                  outlined: true,
                  onPressed: () => ref.invalidate(provider),
                ),
              ],
            )
          : const Padding(
              padding: EdgeInsets.all(DesignSpace.page),
              child: Center(child: CircularProgressIndicator()),
            );
    }
    final event = state.snapshot.event;
    final token = dashboardText(event['share_token']);
    final link = _guestLink(ref.watch(environmentProvider), token)?.toString();
    final open = event['rsvp_open'] != false;
    final busy = state.saving || snapshot.isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.item,
      children: [
        DesignLabel(c.tr('event.live.share_sub')),
        if (link == null)
          DesignLabel(c.tr('event.live.no_link'))
        else ...[
          KitCard(
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              link,
              style: TextStyle(fontSize: 13.5, color: c.muted),
            ),
          ),
          TmsButton(
            label: c.tr('event.live.copy_link'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (c.mounted) designToast(c, c.tr('event.live.link_copied'));
            },
          ),
          TmsButton(
            label: c.tr('event.live.whatsapp'),
            outlined: true,
            onPressed: () => BrowserService.open(
              Uri.https('wa.me', '/', {
                'text': c.tr(
                  'event.live.share_message',
                  namedArgs: {
                    'name': dashboardText(event['name']),
                    'link': link,
                  },
                ),
              }),
            ),
          ),
          TmsButton(
            label: c.tr('event.live.open_page'),
            outlined: true,
            onPressed: () => openEventGuestPage(c, token),
          ),
        ],
        SwitchListTile.adaptive(
          value: open,
          contentPadding: EdgeInsets.zero,
          title: Text(
            c.tr(open ? 'event.live.rsvp_open' : 'event.live.rsvp_closed'),
          ),
          onChanged: busy
              ? null
              : (on) async {
                  try {
                    await ref.read(provider.notifier).setRsvpOpen(on);
                  } on Exception catch (error) {
                    if (c.mounted) designToast(c, eventErrorMessage(c, error));
                  }
                },
        ),
        KitCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Icon(TmsIcons.link, size: 18, color: c.muted),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      c.tr('event.live.personal_title'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      c.tr('event.live.personal_hint'),
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
