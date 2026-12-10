import '../../../shared/animation/slide_up_entrance.dart';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../application/oauth_controller.dart';
import '../domain/account.dart';
import 'widgets/account_action_form.dart';
import 'widgets/sign_out.dart';
import 'awaiting_approval_screen.dart';

class OAuthCallbackScreen extends ConsumerStatefulWidget {
  const OAuthCallbackScreen({super.key});

  @override
  ConsumerState<OAuthCallbackScreen> createState() =>
      _OAuthCallbackScreenState();
}

class _OAuthCallbackScreenState extends ConsumerState<OAuthCallbackScreen> {
  String? _error;

  /// Refused because no workspace is approved yet.
  AccountFailure? _approval;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _complete();
    });
  }

  Future<void> _complete() async {
    final params = context.routeData.queryParams;
    try {
      await ref
          .read(oauthControllerProvider)
          .finish(params.getString('code', ''), params.getString('state', ''));
      if (mounted) TmsRoute.home.reset(context);
    } on AccountFailure catch (error) {
      if (!mounted) return;
      if (error.awaitingApproval || error.declined) {
        setState(() => _approval = error);
      } else {
        setState(() => _error = accountErrorMessage(context, error));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.tr('network.errors.unknown'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_approval case final approval?) {
      return AwaitingApprovalScreen(
        declined: approval.declined,
        message: approval.detail,
        autoCheck: false,
        onSignOut: () async {
          if (await askSignOut(context) && context.mounted) {
            TmsRoute.welcome.reset(context);
          }
        },
      );
    }
    return _status(context);
  }

  Widget _status(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: SlideUpEntrance.staggered([
                  Text(_error!),
                  TextButton(
                    onPressed: () => TmsRoute.signIn.reset(context),
                    child: Text(context.tr('common.sign_in')),
                  ),
                ]),
              ),
      ),
    ),
  );
}
