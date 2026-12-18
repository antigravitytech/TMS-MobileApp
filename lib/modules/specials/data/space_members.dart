import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../../shared/widgets/tms_member_picker.dart' show TmsMember;
import '../../authentication/domain/account.dart';
import '../../home/data/live_dashboard_data.dart';

/// A community's active members, every page, for the people pickers on
/// Specials forms (action item owners, fee members). Each is the member's
/// user id, their name (or email) and job title.
Future<List<TmsMember>> loadSpaceMembers(
  NetworkCallsRepository network,
  String workspaceId,
) async {
  final id = Uri.encodeComponent(workspaceId);
  final members = <TmsMember>[];
  for (var page = 1; ; page++) {
    final body = accountPayload(
      await network.get<Object?>(
        '/workspace/list-members/$id/',
        queryParameters: {'status': 'active', 'page': page, 'page_size': 100},
      ),
    );
    if (body is! DashboardJson || body['items'] is! List) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    for (final row in dashboardRows(body['items'])) {
      final user = dashboardObject(row['user']);
      final userId = dashboardText(user['id']);
      if (userId.isEmpty) continue;
      final name = [
        dashboardText(user['first_name']),
        dashboardText(user['last_name']),
      ].where((part) => part.isNotEmpty).join(' ');
      final email = dashboardText(user['email']);
      members.add((
        id: userId,
        name: name.isEmpty ? (email.isEmpty ? userId : email) : name,
        detail: dashboardText(row['job_title'], email),
        photo: dashboardPhoto(user),
      ));
    }
    if (page >= dashboardInteger(body['total_pages'] ?? page)) return members;
  }
}
