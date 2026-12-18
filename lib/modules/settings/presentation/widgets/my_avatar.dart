import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/widgets/tms_avatar.dart';
import '../../../authentication/application/account_session.dart';
import '../../../authentication/application/current_name.dart';
import '../../application/profile_settings_controller.dart';

/// The signed-in person's avatar: the account's photo when live, the photo
/// picked in the preview otherwise, then their initials.
class MyAvatar extends ConsumerWidget {
  const MyAvatar({
    super.key,
    this.size = 40,
    this.color,
    this.initials,
    this.ring = false,
  });

  final double size;
  final Color? color;

  /// Initials to show instead of ones taken from my name.
  final String? initials;
  final bool ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(environmentProvider).isLive;
    return TmsAvatar(
      name: ref.watch(currentNameProvider).full,
      initials: initials,
      photo: live
          ? ref.watch(accountSessionProvider.select((a) => a?.photo))
          : null,
      bytes: live ? null : ref.watch(previewPhotoProvider),
      color: color,
      size: size,
      ring: ring,
    );
  }
}
