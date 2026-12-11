import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/services/media_service.dart';
import '../../admin/application/onboarding_controller.dart';
import '../../admin/domain/admin.dart';
import '../../authentication/application/account_session.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_home_repository.dart';
import '../../home/data/live_space_projection.dart';
import '../../individual/domain/client_stage.dart';
import '../../individual/application/individual_space.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';

/// The id of the workspace in use, live or local; null while unknown.
final activeWorkspaceIdProvider = Provider<String?>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    final live = ref.watch(activeLiveWorkspaceProvider);
    return live == null ? null : liveWorkspaceShell(live)?.id;
  }
  return ref.watch(localWorkspacesProvider).value?.active?.id;
});

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// A name to greet an invited email with: "ada.obi@x.com" is "Ada".
String inviteFirstName(String email) {
  final part = email.split('@').first.split(RegExp('[._-]')).first;
  final name = part.isEmpty ? email : part;
  return name[0].toUpperCase() + name.substring(1);
}

class IndividualTaskExtras {
  const IndividualTaskExtras({
    this.emails = const [],
    this.badEmail = false,
    this.client = '',
    this.newClient = false,
    this.clientEmail = '',
    this.images = const [],
    this.uploading = false,
  });

  /// People to invite into the workspace with the task.
  final List<String> emails;

  /// The last typed entry wasn't an email address.
  final bool badEmail;

  /// An existing client's name, or the new client's name.
  final String client;
  final bool newClient;
  final String clientEmail;

  /// Pictures uploaded for the description, shown inline in the task.
  final List<ReportFile> images;

  /// An image is on its way to the server.
  final bool uploading;

  IndividualTaskExtras copyWith({
    List<String>? emails,
    bool? badEmail,
    String? client,
    bool? newClient,
    String? clientEmail,
    List<ReportFile>? images,
    bool? uploading,
  }) => IndividualTaskExtras(
    emails: emails ?? this.emails,
    badEmail: badEmail ?? this.badEmail,
    client: client ?? this.client,
    newClient: newClient ?? this.newClient,
    clientEmail: clientEmail ?? this.clientEmail,
    images: images ?? this.images,
    uploading: uploading ?? this.uploading,
  );

  /// The description with each picture written in as `![name](url)`.
  String describe(String text) => [
    text.trim(),
    for (final image in images) '![${image.name}](${image.url})',
  ].where((line) => line.isNotEmpty).join('\n\n');

  /// The uploaded pictures' file ids, sent with the task.
  List<String> get imageIds => [for (final image in images) ?image.id];

  /// Everyone who gets an invite: the typed emails and the new client's.
  List<String> get invites => {
    ...emails,
    if (newClient && _email.hasMatch(clientEmail.trim()))
      clientEmail.trim().toLowerCase(),
  }.toList();
}

/// What happened to the invites sent with a task.
typedef IndividualInvites = ({int sent, List<String> skipped});

final individualTaskExtrasProvider =
    NotifierProvider.autoDispose<
      IndividualTaskExtrasController,
      IndividualTaskExtras
    >(IndividualTaskExtrasController.new);

/// Who an Individual task brings in: invited people and the client.
class IndividualTaskExtrasController extends Notifier<IndividualTaskExtras> {
  @override
  IndividualTaskExtras build() => const IndividualTaskExtras();

  /// Adds the emails in [raw] and returns what wasn't an email.
  String addEmails(String raw) {
    final entries = raw
        .split(RegExp(r'[\s,;]+'))
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();
    if (entries.isEmpty) return '';
    final valid = entries.where(_email.hasMatch);
    state = state.copyWith(
      emails: {...state.emails, ...valid}.toList(),
      badEmail: valid.length < entries.length,
    );
    return entries.where((e) => !_email.hasMatch(e)).join(' ');
  }

  void removeEmail(String email) => state = state.copyWith(
    emails: [...state.emails]..remove(email),
    badEmail: false,
  );

  void typing() {
    if (state.badEmail) state = state.copyWith(badEmail: false);
  }

  /// Picks an existing client, or clears it when picked again.
  void pickClient(String name) =>
      state = state.copyWith(client: state.client == name ? '' : name);

  void newClient(bool value) =>
      state = state.copyWith(newClient: value, client: '', clientEmail: '');

  /// Picks an image and uploads it to the workspace's files. Images need
  /// the server to host them, so mock previews have none. Returns false
  /// when nothing was picked.
  Future<bool> addImage() async {
    final workspaceId = ref.read(activeWorkspaceIdProvider);
    if (state.uploading || workspaceId == null) return false;
    final bytes = await MediaService.pickImageBytes();
    if (bytes == null || !ref.mounted) return false;
    state = state.copyWith(uploading: true);
    try {
      final image = await guardSession(
        ref,
        () => ref
            .read(liveHomeRepositoryProvider)
            .uploadImage(workspaceId, bytes),
      );
      if (ref.mounted) state = state.copyWith(images: [...state.images, image]);
      return true;
    } finally {
      if (ref.mounted) state = state.copyWith(uploading: false);
    }
  }

  void removeImage(ReportFile image) =>
      state = state.copyWith(images: [...state.images]..remove(image));

  void clientName(String name) => state = state.copyWith(client: name);
  void clientEmail(String email) => state = state.copyWith(clientEmail: email);

  /// Adds the new client to Clients and invites everyone listed, then
  /// clears the form for the next task.
  Future<IndividualInvites> send() async {
    final extras = state;
    final workspaceId = ref.read(activeWorkspaceIdProvider);
    final name = extras.client.trim();
    if (extras.newClient && name.isNotEmpty && workspaceId != null) {
      await ref
          .read(individualSpaceProvider(workspaceId).notifier)
          .add(
            WorkspaceRecord(
              id: '',
              section: WorkspaceSection.clients,
              title: name,
              fields: {'role': extras.clientEmail.trim()},
              status: clientStageStatus['active']!,
            ),
          );
    }
    final emails = extras.invites;
    var result = (sent: 0, skipped: const <String>[]);
    if (emails.isNotEmpty) {
      final bulk = await sendBulkInvites(ref, [
        for (final email in emails)
          (
            firstName: inviteFirstName(email),
            lastName: '',
            email: email,
            jobTitle: '',
            role: MemberRole.member,
          ),
      ]);
      final skipped = [for (final s in bulk.skipped) s.email];
      result = (sent: emails.length - skipped.length, skipped: skipped);
    }
    if (ref.mounted) state = const IndividualTaskExtras();
    return result;
  }
}
