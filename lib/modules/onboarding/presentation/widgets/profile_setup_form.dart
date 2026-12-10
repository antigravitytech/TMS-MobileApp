import '../../../../shared/animation/slide_up_entrance.dart';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_text_field.dart';

import 'profile_avatar_picker.dart';

/// "About you": the photo or colour, the web sign-up's text fields (first
/// and last name, work email, optional phone, password) and what you do
/// here. Email and password only show while the account is still to be
/// created.
class ProfileSetupForm extends StatelessWidget {
  const ProfileSetupForm({
    super.key,
    required this.first,
    required this.last,
    required this.email,
    required this.phone,
    required this.password,
    required this.withAccount,
    required this.color,
    required this.photo,
    this.photoUrl,
    required this.roles,
    required this.onPhoto,
    required this.onColor,
    required this.onRole,
    required this.onFirst,
    required this.onLast,
    required this.onEmail,
    required this.onPhone,
    required this.onPassword,
    this.workspace,
    this.workspaceSlug = '',
    this.onWorkspace,
  });

  /// The new Business's name, shown first when it's still to be named.
  final String? workspace;
  final String workspaceSlug;
  final ValueChanged<String>? onWorkspace;

  final String first, last, email, phone, password;

  /// Whether to ask for the work email and password of a new account.
  final bool withAccount;
  final ValueChanged<String> onFirst, onLast, onEmail, onPhone, onPassword;
  final int color;
  final Uint8List? photo;
  final String? photoUrl;
  final Set<String> roles;
  final VoidCallback onPhoto;
  final ValueChanged<int> onColor;
  final ValueChanged<String> onRole;

  static const roleRows = [
    ['common.member', 'common.line_manager'],
    ['onboarding.project_manager', 'common.team_lead'],
  ];

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: SlideUpEntrance.staggered([
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ProfileAvatarPicker(
            first: first,
            last: last,
            color: color,
            photo: photo,
            photoUrl: photoUrl,
            onPhoto: onPhoto,
            onColor: onColor,
          ),
        ),
        if (workspace case final name?)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              TmsTextField(
                labelStyle: _profileLabel(context),
                label: tr('onboarding.setup_name.business'),
                hint: tr('onboarding.setup_name_hint.business'),
                initialValue: name,
                onChanged: onWorkspace,
                autofillHints: const [AutofillHints.organizationName],
              ),
              if (workspaceSlug.isNotEmpty)
                Text(
                  tr(
                    'onboarding.workspace_link',
                    namedArgs: {'url': 'sabipipu.app/$workspaceSlug'},
                  ),
                  style: _profileLabel(context).copyWith(fontSize: 12),
                ),
            ],
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: TmsTextField(
                labelStyle: _profileLabel(context),
                label: tr('common.first_name'),
                initialValue: first,
                onChanged: onFirst,
                autofillHints: [AutofillHints.givenName],
              ),
            ),
            Expanded(
              child: TmsTextField(
                labelStyle: _profileLabel(context),
                label: tr('common.last_name'),
                initialValue: last,
                onChanged: onLast,
                autofillHints: [AutofillHints.familyName],
              ),
            ),
          ],
        ),
        if (withAccount)
          TmsTextField(
            labelStyle: _profileLabel(context),
            label: tr('onboarding.work_email'),
            initialValue: email,
            onChanged: onEmail,
            autofillHints: [AutofillHints.email],
            keyboardType: TextInputType.emailAddress,
          ),
        TmsTextField(
          labelStyle: _profileLabel(context),
          label: tr('onboarding.phone_optional'),
          initialValue: phone,
          onChanged: onPhone,
          autofillHints: [AutofillHints.telephoneNumber],
          keyboardType: TextInputType.phone,
          textInputAction: !withAccount
              ? TextInputAction.done
              : TextInputAction.next,
        ),
        if (withAccount)
          TmsTextField(
            labelStyle: _profileLabel(context),
            label: tr('onboarding.password'),
            hint: tr('onboarding.password_hint'),
            initialValue: password,
            onChanged: onPassword,
            autofillHints: [AutofillHints.newPassword],
            password: true,
            textInputAction: TextInputAction.done,
          ),
        const SizedBox(height: 4),
        _Roles(roles: roles, onRole: onRole),
      ], from: 2),
    );
  }
}

/// "What do you do here? Pick all that apply" chips.
class _Roles extends StatelessWidget {
  const _Roles({required this.roles, required this.onRole});
  final Set<String> roles;
  final ValueChanged<String> onRole;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text.rich(
          TextSpan(
            text: tr('onboarding.what_do_you_do_here'),
            children: [
              TextSpan(
                text: ' ${tr('onboarding.pick_all_that_apply')}',
                style: TextStyle(color: context.profileSetupDim),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.45,
            color: context.profileSetupMuted,
          ),
        ),
        for (final row in ProfileSetupForm.roleRows)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final role in row)
                TmsChip(
                  label: tr(role),
                  selected: roles.contains(role),
                  onTap: () => onRole(role),
                ),
            ],
          ),
      ],
    );
  }
}

TextStyle _profileLabel(BuildContext context) => TextStyle(
  color: context.profileSetupMuted,
  fontSize: 13,
  fontWeight: FontWeight.w500,
  height: 1.45,
);
