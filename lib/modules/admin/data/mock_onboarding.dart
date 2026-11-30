part of 'mock_admin_repository.dart';

const _csvColumns = [
  'Email',
  'First Name',
  'Last Name',
  'Job Title',
  'Role',
  'Team',
  'Reports To',
];

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Signup links, join requests and bulk invites kept in memory.
mixin _MockOnboarding {
  MockAdminData get _data;
  Future<WorkspaceMember> invite(MemberInvite invite);

  Future<List<JoinRequest>> joinRequests() async => List.of(_data.joinRequests);

  Future<void> answerJoinRequest(JoinRequest r, {required bool approve}) async {
    if (approve && !r.verified) {
      throw const AccountFailure(
        NetworkFailureType.conflict,
        detail: 'They need to verify their email first.',
      );
    }
    _data.joinRequests.removeWhere((x) => x.membershipId == r.membershipId);
    if (approve) {
      _data.members.add(
        WorkspaceMember(
          id: r.membershipId,
          name: r.name,
          email: r.email,
          role: MemberRole.member,
          status: MemberStatus.active,
          jobTitle: r.jobTitle,
        ),
      );
    }
  }

  Future<SignupLink> signupLink() async => _data.signupLink;

  String _token() =>
      'k7${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<SignupLink> setSignupLink({required bool enabled}) async =>
      _data.signupLink = enabled
      ? (enabled: true, url: 'https://app.sabipipu.com/join?token=${_token()}')
      : (enabled: false, url: '');

  Future<SignupLink> regenerateSignupLink() async {
    if (!_data.signupLink.enabled) {
      throw const AccountFailure(NetworkFailureType.validation);
    }
    return setSignupLink(enabled: true);
  }

  Future<BulkResult> bulkInvite(List<MemberInvite> invites) async {
    final invited = <String>[];
    final skipped = <({int? row, String email, String reason})>[];
    for (final (i, item) in invites.indexed) {
      final email = item.email.trim().toLowerCase();
      final reason = !_email.hasMatch(email)
          ? 'Enter a valid email address.'
          : _data.members.any((m) => m.email.toLowerCase() == email) ||
                invited.contains(email)
          ? 'An active invite already exists for this email.'
          : null;
      if (reason != null) {
        skipped.add((row: i + 1, email: item.email, reason: reason));
        continue;
      }
      await invite(item);
      invited.add(email);
    }
    return (total: invites.length, invited: invited, skipped: skipped);
  }

  Future<BulkResult> uploadCsv(String path, String name) async {
    final lines = const LineSplitter()
        .convert(await File(path).readAsString())
        .where((l) => l.trim().isNotEmpty)
        .toList();
    final header = lines.isEmpty
        ? const <String>[]
        : [for (final h in lines.first.split(',')) h.trim().toLowerCase()];
    if (header.join(',') != _csvColumns.map((c) => c.toLowerCase()).join(',')) {
      throw const AccountFailure(
        NetworkFailureType.validation,
        detail:
            'Use the template’s columns: Email, First Name, Last Name, Job Title, Role, Team, Reports To.',
      );
    }
    final rows = [
      for (final line in lines.skip(1))
        [for (final cell in line.split(',')) cell.trim()],
    ];
    final result = await bulkInvite([
      for (final r in rows)
        (
          email: r.elementAtOrNull(0) ?? '',
          firstName: r.elementAtOrNull(1) ?? '',
          lastName: r.elementAtOrNull(2) ?? '',
          jobTitle: r.elementAtOrNull(3) ?? '',
          role: r.elementAtOrNull(4) == 'admin'
              ? MemberRole.admin
              : MemberRole.member,
        ),
    ]);
    // CSV rows count from 2: the header is row 1.
    return (
      total: result.total,
      invited: result.invited,
      skipped: [
        for (final s in result.skipped)
          (row: (s.row ?? 0) + 1, email: s.email, reason: s.reason),
      ],
    );
  }

  Future<Uint8List> csvTemplate() async =>
      Uint8List.fromList(utf8.encode('${_csvColumns.join(',')}\n'));
}
