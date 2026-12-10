import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../admin/application/admin_controller.dart';
import '../../../admin/domain/admin.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;

/// Invites someone to the family space by name and email, as the web
/// household page does. They join as a member once they accept.
Future<void> showHouseholdInvite(BuildContext context) => designSheet<void>(
  context,
  title: context.tr('household.invite.title'),
  builder: (_) => const _HouseholdInvite(),
);

class _HouseholdInvite extends ConsumerStatefulWidget {
  const _HouseholdInvite();
  @override
  ConsumerState<_HouseholdInvite> createState() => _HouseholdInviteState();
}

class _HouseholdInviteState extends ConsumerState<_HouseholdInvite> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final [first, ...rest] = _name.text.trim().split(RegExp(r'\s+'));
    final MemberInvite invite = (
      firstName: first,
      lastName: rest.join(' '),
      email: _email.text.trim().toLowerCase(),
      jobTitle: '',
      role: MemberRole.member,
    );
    final error = inviteError(invite, ref.read(membersProvider).value ?? []);
    if (error != null) return setState(() => _error = context.tr(error));
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(membersProvider.notifier).invite(invite);
      if (!mounted) return;
      final sent = context.tr(
        'household.invite.sent',
        namedArgs: {'email': invite.email},
      );
      Navigator.pop(context);
      designToast(context, sent);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the member list loaded so duplicate emails are caught here.
    ref.watch(membersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: context.tr('household.invite.name'),
          controller: _name,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        TmsTextField(
          label: context.tr('household.invite.email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          errorText: _error,
          onChanged: (_) => setState(() => _error = null),
        ),
        TmsButton(
          label: context.tr('household.invite.send'),
          busy: _busy,
          onPressed: _name.text.trim().isEmpty || _email.text.trim().isEmpty
              ? null
              : _send,
        ),
      ],
    );
  }
}
