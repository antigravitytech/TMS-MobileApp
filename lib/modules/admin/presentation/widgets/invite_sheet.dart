import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';
import 'add_users_forms.dart';
import 'admin_ui.dart';

Future<void> showInviteSheet(BuildContext context) => designSheet<void>(
  context,
  title: context.tr('admin.invite.title'),
  builder: (_) => const _AddUsers(),
);

enum _Mode { one, several, csv, link }

/// One person, several at once, a CSV file or the signup link.
class _AddUsers extends StatefulWidget {
  const _AddUsers();
  @override
  State<_AddUsers> createState() => _AddUsersState();
}

class _AddUsersState extends State<_AddUsers> {
  var _mode = _Mode.one;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      TmsChipRow(
        padding: 0,
        children: [
          for (final m in _Mode.values)
            TmsChip(
              label: context.tr('admin.add_modes.${m.name}'),
              compact: true,
              selected: _mode == m,
              onTap: () => setState(() => _mode = m),
            ),
        ],
      ),
      switch (_mode) {
        _Mode.one => const _InviteForm(),
        _Mode.several => const BulkInviteForm(),
        _Mode.csv => const CsvInviteForm(),
        _Mode.link => const SignupLinkForm(),
      },
    ],
  );
}

class _InviteForm extends ConsumerStatefulWidget {
  const _InviteForm();
  @override
  ConsumerState<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends ConsumerState<_InviteForm> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _job = TextEditingController();
  var _admin = false;
  var _another = false;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _job]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final invite = (
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      email: _email.text.trim(),
      jobTitle: _job.text.trim(),
      role: _admin ? MemberRole.admin : MemberRole.member,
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
      final toast = context.tr(
        'admin.invite.sent_to',
        namedArgs: {'email': invite.email},
      );
      if (_another) {
        for (final c in [_first, _last, _email, _job]) {
          c.clear();
        }
        setState(() {
          _busy = false;
          _admin = false;
        });
        designToast(context, toast);
      } else {
        Navigator.pop(context);
        designToast(context, toast);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.field,
    children: [
      DesignLabel(context.tr('admin.invite.body')),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: TmsTextField(
              label: context.tr('admin.invite.first_name'),
              controller: _first,
            ),
          ),
          Expanded(
            child: TmsTextField(
              label: context.tr('admin.invite.last_name'),
              controller: _last,
            ),
          ),
        ],
      ),
      TmsTextField(
        label: context.tr('admin.invite.email'),
        hint: context.tr('admin.invite.email_hint'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        errorText: _error,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
      ),
      TmsTextField(
        label: context.tr('admin.invite.job_title'),
        hint: context.tr('admin.invite.job_hint'),
        controller: _job,
      ),
      DesignSection(
        children: [
          AdminSwitch(
            title: context.tr('admin.members.admin_access'),
            subtitle: context.tr('admin.members.admin_access_body'),
            value: _admin,
            onChanged: (v) => setState(() => _admin = v),
          ),
          AdminSwitch(
            title: context.tr('admin.invite.another'),
            value: _another,
            onChanged: (v) => setState(() => _another = v),
          ),
        ],
      ),
      TmsButton(
        label: context.tr('admin.invite.send'),
        busy: _busy,
        trailingIcon: TmsIcons.send,
        onPressed: _send,
      ),
    ],
  );
}
