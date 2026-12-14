import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/authorized_download.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/admin.dart';

/// The People list's CSV and an invite's copyable link. Live only; the
/// preview's people have no server records.
final peopleAdminRepositoryProvider = Provider<PeopleAdminRepository?>(
  (ref) => ref.watch(environmentProvider).isLive
      ? PeopleAdminRepository(
          ref.watch(networkCallsRepositoryProvider),
          ref.watch(authorizedDownloadProvider),
          workspace: ref.watch(activeLiveWorkspaceProvider),
        )
      : null,
);

class PeopleAdminRepository {
  const PeopleAdminRepository(this._network, this._download, {this.workspace});

  final NetworkCallsRepository _network;
  final AuthorizedDownload _download;
  final AccountWorkspace? workspace;

  String get _ws {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return Uri.encodeComponent(id);
  }

  /// `people.csv`: Name, Email, Access, Job title, Team, Reports to,
  /// Status and Last active.
  Future<Uint8List> exportPeople() async =>
      accountPayload(await _download.get('/people/export-people/$_ws/'));

  /// A pending invite's link. An expired invite answers `400`; resend it.
  Future<String> inviteLink(WorkspaceMember invite) async {
    final body = accountPayload(
      await _network.get<Object>(
        '/workspace/get-invite-link/$_ws/${Uri.encodeComponent(invite.id)}/',
      ),
    );
    final url = body is Map ? body['invite_url'] : null;
    if (url is! String || url.isEmpty) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return url;
  }
}
