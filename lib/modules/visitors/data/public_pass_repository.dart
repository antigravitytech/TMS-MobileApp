import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';

typedef PublicPass = ({
  String code,
  String guest,
  String organization,
  String desk,
  String? host,
  String status,
  DateTime validOn,
  String? directions,
  String? reply,
  DateTime? holdUntil,
});

class PublicPassRepository {
  const PublicPassRepository(this.network);
  final NetworkCallsRepository network;
  Future<PublicPass> load(String code) async {
    final row = accountPayload(
      await network.get<Map<String, dynamic>>(
        '/visitor/public-pass/${Uri.encodeComponent(code)}/',
        withToken: false,
      ),
    );
    try {
      return (
        code: row['code'] as String,
        guest: row['guest_name'] as String,
        organization: row['organization'] as String,
        desk: row['desk'] as String,
        host: row['host_name'] as String?,
        status: row['status'] as String,
        validOn: DateTime.parse(row['valid_on'] as String),
        directions: row['directions'] as String?,
        reply: row['reply'] as String?,
        holdUntil: DateTime.tryParse(
          row['hold_until'] as String? ?? '',
        )?.toLocal(),
      );
    } on Object {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  Future<void> act(String code, String action) async {
    final response = await network.post<dynamic>(
      '/visitor/public-pass-action/${Uri.encodeComponent(code)}/',
      data: {'action': action},
      withToken: false,
    );
    if (!response.isSuccess) accountPayload(response);
  }
}
