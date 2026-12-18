import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/widgets/tms_avatar.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../../shared/widgets/tms_unsaved_guard.dart';
import '../../authentication/domain/account.dart';
import '../application/profile_settings_controller.dart';

/// Settings › Profile: photo, name, job title, department and phone.
class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  Future<void> _photo(BuildContext context, ProfileSettings notifier) async {
    final result = await notifier.pickPhoto();
    if (result == PhotoPick.failed && context.mounted) {
      designToast(context, context.tr('settings.profile.photo_failed'));
    }
  }

  Future<void> _save(BuildContext context, ProfileSettings notifier) async {
    FocusScope.of(context).unfocus();
    try {
      final result = await notifier.save();
      if (!context.mounted) return;
      switch (result) {
        case ProfileSave.saved:
          designToast(context, context.tr('settings.profile.saved'));
        case ProfileSave.needName:
          designToast(context, context.tr('settings.profile.need_name'));
        case ProfileSave.unchanged:
          break;
      }
    } catch (error) {
      if (context.mounted) {
        designToast(
          context,
          error is AccountFailure
              ? error.type.localizedMessage(context)
              : context.tr('network.errors.unknown'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(profileSettingsProvider);
    final notifier = ref.read(profileSettingsProvider.notifier);
    Widget field(
      ProfileField f,
      String label, {
      TextInputType? type,
      String? hint,
      Iterable<String>? autofill,
    }) => TmsTextField(
      label: label,
      hint: hint,
      initialValue: draft[f],
      enabled: !draft.saving,
      keyboardType: type,
      autofillHints: autofill,
      errorText: f == ProfileField.first && draft.nameMissing
          ? context.tr('settings.profile.need_name')
          : null,
      onChanged: (value) => notifier.set(f, value),
    );
    return UnsavedChangesGuard(
      dirty: draft.dirty && !draft.saving,
      child: DesignPage(
        title: context.tr('common.profile'),
        subtitle: context.tr('settings.profile.intro'),
        subtitleBelow: true,
        gap: DesignSpace.section,
        footer: TmsButton(
          label: context.tr('common.save_profile'),
          busy: draft.saving,
          busyLabel: context.tr('settings.saving'),
          onPressed: draft.dirty ? () => _save(context, notifier) : null,
        ),
        children: [
          _IdentityCard(draft: draft, onPhoto: () => _photo(context, notifier)),
          AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.field,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: DesignSpace.item,
                  children: [
                    Expanded(
                      child: field(
                        ProfileField.first,
                        context.tr('common.first_name'),
                        autofill: const [AutofillHints.givenName],
                      ),
                    ),
                    Expanded(
                      child: field(
                        ProfileField.last,
                        context.tr('common.last_name'),
                        autofill: const [AutofillHints.familyName],
                      ),
                    ),
                  ],
                ),
                field(
                  ProfileField.job,
                  context.tr('common.job_title'),
                  autofill: const [AutofillHints.jobTitle],
                ),
                field(
                  ProfileField.department,
                  context.tr('settings.profile.department'),
                  hint: context.tr('settings.profile.department_hint'),
                ),
                field(
                  ProfileField.phone,
                  context.tr('settings.profile.phone'),
                  type: TextInputType.phone,
                  autofill: const [AutofillHints.telephoneNumber],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The photo, with the name and role as colleagues will see them.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.draft, required this.onPhoto});
  final ProfileDraft draft;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final name = [
      draft[ProfileField.first],
      draft[ProfileField.last],
    ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');
    final role = [
      draft[ProfileField.job],
      draft[ProfileField.department],
    ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' · ');
    final hasPhoto =
        draft.photo != null ||
        draft.savedPhoto != null ||
        (draft.photoUrl?.isNotEmpty ?? false);
    return DesignCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        spacing: 16,
        children: [
          Semantics(
            button: true,
            label: context.tr('settings.profile.photo'),
            child: GestureDetector(
              onTap: draft.saving ? null : onPhoto,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Hero(
                    tag: 'settings-avatar',
                    child: TmsAvatar(
                      initials: draft.initials,
                      color: KitColor.avatar(1),
                      bytes: draft.photo ?? draft.savedPhoto,
                      photo: draft.photoUrl,
                      size: 76,
                      ring: true,
                    ),
                  ),
                  PositionedDirectional(
                    end: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: DesignColor.purple,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.panel, width: 3),
                      ),
                      child: const Icon(
                        TmsIcons.camera,
                        size: 14,
                        color: DesignColor.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  name.isEmpty ? context.tr('settings.profile.no_name') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                  ),
                ),
                if (role.isNotEmpty)
                  Text(
                    role,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: draft.saving ? null : onPhoto,
                  icon: const Icon(TmsIcons.camera, size: 16),
                  label: Text(
                    context.tr(
                      hasPhoto
                          ? 'settings.profile.change_photo'
                          : 'settings.profile.upload_photo',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.foreground,
                    side: BorderSide(color: context.outline),
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
