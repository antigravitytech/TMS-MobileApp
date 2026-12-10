import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/animation/slide_up_entrance.dart';
import '../../application/profile_setup_state.dart';
import 'profile_avatar_picker.dart';

/// The profile steps' Continue (or Finish setup) and Skip for now. While a
/// request runs, Continue stays lit and shows a spinner.
class ProfileSetupButtons extends StatelessWidget {
  const ProfileSetupButtons({
    super.key,
    required this.setup,
    required this.style,
    required this.onNext,
    required this.onSkip,
  });

  final ProfileSetupState setup;
  final TextStyle? style;
  final VoidCallback onNext, onSkip;

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final isProfile = setup.step == ProfileSetupStep.profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: SlideUpEntrance.staggered([
          TmsButton(
            label: tr(
              setup.step == ProfileSetupStep.birthday
                  ? 'onboarding.finish_setup'
                  : 'common.continue',
            ),
            textStyle: style,
            busy: setup.saving,
            onPressed: setup.canContinue ? onNext : null,
          ),
          // About you is required, so it can't be skipped.
          if (!isProfile)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.profileSetupMuted,
                minimumSize: const Size(0, 52),
                textStyle: style,
              ),
              onPressed: setup.saving ? null : onSkip,
              child: Text(tr('onboarding.skip_for_now')),
            ),
        ], from: 8),
      ),
    );
  }
}
