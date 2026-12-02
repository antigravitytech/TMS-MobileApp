import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/media_service.dart';
import '../../authentication/application/account_session.dart';
import '../../onboarding/data/profile_setup_repository.dart';
import '../../workspace/application/workspace_preview.dart';

/// The photo picked in the preview, which has no server to keep it.
final previewPhotoProvider = NotifierProvider<PreviewPhoto, Uint8List?>(
  PreviewPhoto.new,
);

class PreviewPhoto extends Notifier<Uint8List?> {
  @override
  Uint8List? build() => null;
  void set(Uint8List? bytes) => state = bytes;
}

enum ProfileField { first, last, job, department, phone }

/// Settings › Profile, as edited.
class ProfileDraft {
  const ProfileDraft({
    required this.values,
    required this.saved,
    this.photo,
    this.savedPhoto,
    this.photoUrl,
    this.saving = false,
  });

  final Map<ProfileField, String> values, saved;

  /// A newly picked photo, not yet saved.
  final Uint8List? photo;

  /// The preview's saved photo; live accounts use [photoUrl].
  final Uint8List? savedPhoto;
  final String? photoUrl;
  final bool saving;

  String operator [](ProfileField field) => values[field] ?? '';

  bool get dirty =>
      photo != null ||
      ProfileField.values.any((f) => this[f].trim() != (saved[f] ?? ''));

  bool get nameMissing => this[ProfileField.first].trim().isEmpty;

  String get initials => [this[ProfileField.first], this[ProfileField.last]]
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .map((name) => name.substring(0, 1).toUpperCase())
      .join();

  ProfileDraft copyWith({
    Map<ProfileField, String>? values,
    Map<ProfileField, String>? saved,
    Uint8List? photo,
    bool? saving,
  }) => ProfileDraft(
    values: values ?? this.values,
    saved: saved ?? this.saved,
    photo: photo ?? this.photo,
    savedPhoto: savedPhoto,
    photoUrl: photoUrl,
    saving: saving ?? this.saving,
  );
}

enum PhotoPick { picked, cancelled, failed }

enum ProfileSave { saved, unchanged, needName }

final profileSettingsProvider =
    NotifierProvider.autoDispose<ProfileSettings, ProfileDraft>(
      ProfileSettings.new,
    );

class ProfileSettings extends Notifier<ProfileDraft> {
  bool get _live => ref.read(environmentProvider).isLive;

  @override
  ProfileDraft build() {
    final account = ref.read(accountSessionProvider);
    final preview = ref.read(workspacePreviewProvider);
    final values = _live
        ? {
            ProfileField.first: account?.firstName ?? '',
            ProfileField.last: account?.lastName ?? '',
            ProfileField.job: account?.jobTitle ?? '',
            ProfileField.department: account?.department ?? '',
            ProfileField.phone: account?.phone ?? '',
          }
        : {
            ProfileField.first: preview.firstName,
            ProfileField.last: preview.lastName,
            ProfileField.job: preview.jobTitle,
            ProfileField.department: preview.department,
            ProfileField.phone: preview.phone,
          };
    return ProfileDraft(
      values: values,
      saved: values,
      savedPhoto: _live ? null : ref.read(previewPhotoProvider),
      photoUrl: _live ? account?.photo : null,
    );
  }

  void set(ProfileField field, String value) =>
      state = state.copyWith(values: {...state.values, field: value});

  Future<PhotoPick> pickPhoto() async {
    try {
      final bytes = await MediaService.pickImageBytes();
      if (bytes == null || !ref.mounted) return PhotoPick.cancelled;
      state = state.copyWith(photo: bytes);
      return PhotoPick.picked;
    } on Object {
      return PhotoPick.failed;
    }
  }

  Future<ProfileSave> save() async {
    final draft = state;
    if (draft.saving) return ProfileSave.unchanged;
    if (draft.nameMissing) return ProfileSave.needName;
    if (!draft.dirty) return ProfileSave.unchanged;
    state = draft.copyWith(saving: true);
    try {
      String v(ProfileField f) => draft[f].trim();
      final account = await guardSession(
        ref,
        () => ref
            .read(profileSetupRepositoryProvider)
            .saveProfile(
              v(ProfileField.first),
              v(ProfileField.last),
              v(ProfileField.job),
              _live ? draft.photo : null,
              department: v(ProfileField.department),
              phone: v(ProfileField.phone),
            ),
      );
      if (account != null) {
        ref.read(accountSessionProvider.notifier).update(account);
      }
      if (!_live && draft.photo != null) {
        ref.read(previewPhotoProvider.notifier).set(draft.photo);
      }
      if (!ref.mounted) return ProfileSave.saved;
      final saved = {for (final f in ProfileField.values) f: v(f)};
      state = ProfileDraft(
        values: saved,
        saved: saved,
        savedPhoto: _live ? null : draft.photo ?? draft.savedPhoto,
        photoUrl: account?.photo ?? draft.photoUrl,
      );
      return ProfileSave.saved;
    } finally {
      if (ref.mounted && state.saving) state = state.copyWith(saving: false);
    }
  }
}
