import 'dart:typed_data';

/// The sign-up's profile pages: About you, Verify your email, Birthday.
/// Notification preferences need an approved workspace, so they're set
/// later in Settings rather than here.
enum ProfileSetupStep { profile, verify, birthday }

enum ProfileSetupResult {
  stay,
  complete,

  photoFailed,
  saveFailed,

  /// Creating the account, changing its email or verifying it failed;
  /// [ProfileSetupNotifier.failure] says why.
  accountFailed,
  expired,
}

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _codePattern = RegExp(r'^\d{6}$');

class ProfileSetupState {
  const ProfileSetupState({
    required this.birthday,
    this.first = 'Chioma',
    this.last = 'Okafor',
    this.job = 'Tech Lead',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.code = '',
    this.workspace = '',
    this.askWorkspace = false,
    this.withAccount = false,
    this.showAccount = false,
    this.changingEmail = false,
    this.verified = false,
    this.color = 0,
    this.photo,
    this.photoUrl,
    this.step = ProfileSetupStep.profile,
    this.birthdayVisible = true,
    this.saving = false,
    this.roles = const {
      'common.member',
      'common.line_manager',
      'common.team_lead',
    },
  });

  final String first, last, job, email, phone, password;

  /// The 6-digit verification code being typed.
  final String code;

  /// The new Business workspace's name, asked on "About you" when
  /// [askWorkspace] is set.
  final String workspace;
  final bool askWorkspace;

  /// The workspace's link slug, as shown under its name.
  String get workspaceSlug => workspace
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  /// "About you" also creates the account, so email and password are
  /// required.
  final bool withAccount;

  /// Whether "About you" shows the email and password fields. The preview
  /// shows them as the design does without creating an account.
  final bool showAccount;

  /// Back on "About you" from "Wrong email?": continuing changes the new
  /// account's email, which needs the password again.
  final bool changingEmail;

  /// The email is confirmed, so "Verify your email" isn't shown again.
  final bool verified;

  final int color;
  final Uint8List? photo;
  final String? photoUrl;
  final ProfileSetupStep step;
  final DateTime birthday;
  final bool birthdayVisible, saving;
  final Set<String> roles;

  bool get canContinue =>
      !saving &&
      switch (step) {
        ProfileSetupStep.profile =>
          first.trim().isNotEmpty &&
              (!askWorkspace || workspaceSlug.isNotEmpty) &&
              (!(withAccount || changingEmail) ||
                  (_emailPattern.hasMatch(email.trim()) &&
                      password.length >= 8 &&
                      password.length <= 128)),
        ProfileSetupStep.verify => _codePattern.hasMatch(code.trim()),
        ProfileSetupStep.birthday => true,
      };

  int get daysInBirthdayMonth => _daysInMonth(birthday.year, birthday.month);

  Iterable<int> get birthdayYears sync* {
    for (var year = DateTime.now().year; year >= 1900; year--) {
      yield year;
    }
  }

  ProfileSetupState copyWith({
    String? first,
    String? last,
    String? job,
    String? email,
    String? phone,
    String? password,
    String? code,
    String? workspace,
    bool? askWorkspace,
    bool? withAccount,
    bool? changingEmail,
    bool? verified,
    int? color,
    Uint8List? photo,
    bool clearPhoto = false,
    ProfileSetupStep? step,
    DateTime? birthday,
    bool? birthdayVisible,
    bool? saving,
    Set<String>? roles,
  }) => ProfileSetupState(
    first: first ?? this.first,
    last: last ?? this.last,
    job: job ?? this.job,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    password: password ?? this.password,
    code: code ?? this.code,
    workspace: workspace ?? this.workspace,
    askWorkspace: askWorkspace ?? this.askWorkspace,
    withAccount: withAccount ?? this.withAccount,
    showAccount: showAccount,
    changingEmail: changingEmail ?? this.changingEmail,
    verified: verified ?? this.verified,
    color: color ?? this.color,
    photo: clearPhoto ? null : photo ?? this.photo,
    photoUrl: clearPhoto ? null : photoUrl,
    step: step ?? this.step,
    birthday: birthday ?? this.birthday,
    birthdayVisible: birthdayVisible ?? this.birthdayVisible,
    saving: saving ?? this.saving,
    roles: roles ?? this.roles,
  );
}

int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
