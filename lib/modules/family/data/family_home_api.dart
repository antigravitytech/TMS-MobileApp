import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../home/data/live_dashboard_data.dart';
import '../../individual/data/individual_space_repository.dart'
    show spaceAmount;

final familyHomeMembersProvider = FutureProvider.autoDispose
    .family<List<DashboardJson>, String>((ref, id) {
      final workspace = ref.watch(activeLiveWorkspaceProvider);
      ref.watch(accountSessionProvider.select((account) => account?.id));
      final network = ref.watch(networkCallsRepositoryProvider);
      return guardSession(ref, () async {
        if (workspace?.id != id || workspace?.kind != 'family') {
          throw const AccountFailure(NetworkFailureType.forbidden);
        }
        final members = <DashboardJson>[];
        for (var page = 1; ; page++) {
          final body = accountPayload(
            await network.get<Object?>(
              '/workspace/list-members/${Uri.encodeComponent(id)}/',
              queryParameters: {
                'status': 'active',
                'page_size': 100,
                'page': page,
              },
            ),
          );
          final rows = body is Map ? body['items'] : body;
          if (rows is! List) {
            throw const AccountFailure(NetworkFailureType.invalidResponse);
          }
          members.addAll(
            dashboardRows(rows).where(
              (row) => row['status'] == null || row['status'] == 'active',
            ),
          );
          if (body is! Map ||
              page >= (dashboardCount(body['total_pages']) ?? page)) {
            return members;
          }
        }
      });
    }, retry: (_, _) => null);

Future<Object?> postFamilyAction(
  NetworkCallsRepository network,
  String workspaceId,
  Map<String, Object?> body,
) async => accountPayload(
  await network.post<Object?>(
    '/home/family-action/${Uri.encodeComponent(workspaceId)}/',
    data: body,
  ),
);

Map<String, Object?> familyAddErrand(String who, String title, int issued) => {
  'action': 'add_errand',
  'who': who,
  'title': title,
  if (issued > 0) 'issued': spaceAmount(issued),
};

Map<String, Object?> familyChangeReceived(String id) => {
  'action': 'change_received',
  'errand_id': id,
};

Map<String, Object?> familyAwardPoints(String userId, int points) => {
  'action': 'award_points',
  'user_id': userId,
  'amount': points,
};

Map<String, Object?> familyVisitorDecision(String id, {required bool allow}) =>
    {
      'action': 'visitor',
      'decision': allow ? 'allowed' : 'wait',
      'visitor_id': id,
    };
