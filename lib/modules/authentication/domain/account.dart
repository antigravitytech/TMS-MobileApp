import '../../../core/network/api_response.dart';

class Account {
  const Account({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.verified,
    this.jobTitle = '',
    this.department = '',
    this.phone = '',
    this.photo,
    this.theme,
    this.birthday,
    this.birthdayVisible = true,
  });

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: json['id'] as String,
    email: json['email'] as String,
    firstName: json['first_name'] as String? ?? '',
    lastName: json['last_name'] as String? ?? '',
    verified: json['is_verified'] as bool,
    jobTitle: json['job_title'] as String? ?? '',
    department: json['department'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    photo: json['photo'] as String?,
    theme: json['theme'] as String?,
    birthday: DateTime.tryParse(json['date_of_birth'] as String? ?? ''),
    birthdayVisible: json['birthday_visibility'] != 'private',
  );

  final String id, email, firstName, lastName, jobTitle, department, phone;
  final String? photo, theme;
  final DateTime? birthday;
  final bool verified, birthdayVisible;

  /// This account after a birthday change, which the server returns on its own.
  Account withBirthday(DateTime? date, bool visible) => Account(
    id: id,
    email: email,
    firstName: firstName,
    lastName: lastName,
    verified: verified,
    jobTitle: jobTitle,
    department: department,
    phone: phone,
    photo: photo,
    theme: theme,
    birthday: date,
    birthdayVisible: visible,
  );
}

class AccountWorkspace {
  AccountWorkspace.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      kind = json['kind'] as String,
      subtype = json['subtype'] as String?,
      approval = json['approval_status'] as String,
      rejectionReason = json['rejected_reason'] as String?;

  final String id, name, kind, approval;
  final String? subtype, rejectionReason;

  @override
  bool operator ==(Object other) =>
      other is AccountWorkspace &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.approval == approval &&
      other.subtype == subtype &&
      other.rejectionReason == rejectionReason;

  @override
  int get hashCode =>
      Object.hash(id, name, kind, approval, subtype, rejectionReason);
}

class AccountFailure implements Exception {
  const AccountFailure(this.type, {this.code, this.detail});

  final NetworkFailureType type;
  final String? code;

  /// The server's message, such as which workspace awaits approval.
  final String? detail;

  /// Sign-up found an account for the email that the password doesn't open.
  static const emailRegistered = 'email_registered';

  /// Sign-in was refused: no account for the email, or the wrong password.
  static const invalidCredentials = 'invalid_credentials';

  /// Sign-in was refused because no workspace is approved yet.
  bool get awaitingApproval => code == 'workspace_pending_approval';

  /// Sign-in was refused because every workspace was declined.
  bool get declined => code == 'workspace_rejected';

  @override
  String toString() => 'AccountFailure(${type.name})';
}

T accountPayload<T>(ApiResponse<T> response) {
  if (response.hasData) return response.data as T;
  final body = response.response?.data;
  throw AccountFailure(
    response.failureType ?? NetworkFailureType.invalidResponse,
    code: body is Map && body['code'] is String ? body['code'] as String : null,
    detail: body is Map && body['detail'] is String
        ? body['detail'] as String
        : null,
  );
}

/// Keep authentication failures visible when another request in the same
/// batch also fails.
void requireAuthorizedResponses(Iterable<ApiResponse<dynamic>> responses) {
  for (final response in responses) {
    if (response.statusCode == 401 ||
        response.failureType == NetworkFailureType.unauthorized) {
      throw const AccountFailure(NetworkFailureType.unauthorized);
    }
  }
}
