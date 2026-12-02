import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/visit_pass.dart';

part 'live_visitors_repository.dart';
part 'mock_visitors_repository.dart';

final visitorsRepositoryProvider = Provider<VisitorsRepository>((ref) {
  if (!ref.watch(environmentProvider).isLive) return MockVisitorsRepository();
  return LiveVisitorsRepository(
    ref.watch(networkCallsRepositoryProvider),
    workspace: ref.watch(activeLiveWorkspaceProvider),
  );
});

abstract class VisitorsRepository {
  /// How often the guest list should refresh while open; null when it only
  /// changes locally.
  Duration? get polling;

  /// My guests today and upcoming invitations; with [desk], every pass for
  /// today (front desk only).
  Future<List<VisitPass>> passes({bool desk = false});

  /// Invites a guest to [deskId] (the default desk when null). A [walkIn]
  /// arrives immediately and must be for today (front desk only).
  Future<VisitPass> invite(
    GuestInvite invite, {
    String? deskId,
    bool walkIn = false,
    int partySize = 1,
    String? phone,
    String? hostId,
  });

  /// Admits, holds (for 10 minutes) or declines a waiting guest.
  Future<VisitPass> answer(
    VisitPass pass,
    GuestAnswer answer, {
    int minutes = 10,
    String note = '',
  });

  /// The workspace's desks, such as an estate's blocks.
  Future<List<VisitorDesk>> desks();

  /// Finds a pass by the code the guest shows (front desk only).
  Future<VisitPass> findPass(String code);

  /// Arrives, pings, sends in, lets out or cancels a pass.
  Future<VisitPass> act(VisitPass pass, PassAction action);
}
