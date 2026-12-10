import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../application/account_session.dart';

/// Asks before signing out, then goes straight to Welcome.
///
/// Welcome opens first and the session clears behind it, so screens that
/// react to a missing account never show on the way out.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  if (!await askSignOut(context) || !context.mounted) return;
  await signOutToWelcome(context, ref);
}

/// The sign-out confirmation on its own; true when the user confirms.
Future<bool> askSignOut(BuildContext context) => showTmsConfirmDialog(
  context,
  title: context.tr('authentication.sign_out_title'),
  message: context.tr('authentication.sign_out_message'),
  confirmLabel: context.tr('common.sign_out'),
  icon: TmsIcons.logout,
  destructive: true,
);

/// Opens Welcome, then clears the session. A failed server sign-out still
/// clears the local session, so it isn't reported.
Future<void> signOutToWelcome(BuildContext context, WidgetRef ref) async {
  final session = ref.read(accountSessionProvider.notifier);
  TmsRoute.welcome.reset(context);
  try {
    await session.signOut(byUser: true);
  } catch (_) {}
}

/// Sends this screen to Sign in when the session expires. A sign-out the
/// user chose already went to Welcome, so it's left alone.
void listenForExpiredSession(BuildContext context, WidgetRef ref) {
  ref.listen(accountSessionProvider, (previous, next) {
    if (previous != null &&
        next == null &&
        context.mounted &&
        !ref.read(accountSessionProvider.notifier).signedOutByUser) {
      TmsRoute.signIn.reset(context);
    }
  });
}
