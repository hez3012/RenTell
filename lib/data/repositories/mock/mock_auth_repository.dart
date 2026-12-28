import '../../models/tenant_enrollment.dart';
import '../../models/user_profile.dart';
import '../auth_repository.dart';
import 'mock_database.dart';

class _MockAccount {
  _MockAccount({required this.profile, required this.password});

  UserProfile profile;
  String password;
  TenantEnrollmentInfo? enrollment;
}

/// In-memory auth mock for the frontend-first phase.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._db) {
    _seedDemoAccounts();
  }

  final MockDatabase _db;
  final Map<String, _MockAccount> _accounts = <String, _MockAccount>{};
  String? _currentEmail;

  static const String demoPassword = 'Rentell123!';
  static const String demoInvitationCode = 'K7M4P9QX';

  static const InvitationPreview demoInvitationPreview = InvitationPreview(
    propertyName: 'Reyes Boarding House',
    roomLabel: 'Room 101',
    groupName: 'Santos Family',
  );

  void _seedDemoAccounts() {
    _accounts[_db.ownerProfile.email.toLowerCase()] = _MockAccount(
      profile: _db.ownerProfile,
      password: demoPassword,
    );
    _accounts[_db.tenantProfile.email.toLowerCase()] = _MockAccount(
      profile: _db.tenantProfile,
      password: demoPassword,
    );
  }

  String _key(String email) => email.trim().toLowerCase();

  AuthResult _resultFor(_MockAccount account) =>
      AuthResult(profile: account.profile, enrollment: account.enrollment);

  @override
  Future<AuthResult?> restoreSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final String? email = _currentEmail;
    if (email == null) return null;
    final _MockAccount? account = _accounts[email];
    if (account == null) return null;
    return _resultFor(account);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final _MockAccount? account = _accounts[_key(email)];
    if (account == null || account.password != password) {
      throw const AuthException('Incorrect email or password.');
    }
    _currentEmail = _key(email);
    return _resultFor(account);
  }

  @override
  Future<AuthResult> signInDemo(AppRole role) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final String email = role == AppRole.owner
        ? _db.ownerProfile.email
        : _db.tenantProfile.email;
    _currentEmail = _key(email);
    return _resultFor(_accounts[_key(email)]!);
  }

  @override
  Future<AuthResult> register({
    required AppRole role,
    required String email,
    required String password,
    required String displayName,
    required String contactNumber,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final String key = _key(email);
    if (_accounts.containsKey(key)) {
      throw const AuthException(
        'This Google account is already registered. Please log in instead.',
      );
    }
    final String id =
        '${role.name}-${DateTime.now().microsecondsSinceEpoch.toString()}';
    final UserProfile profile = UserProfile(
      id: id,
      role: role,
      displayName: displayName.trim(),
      email: email.trim(),
      contactNumber: contactNumber.trim(),
      onboardingStep: role == AppRole.owner ? 'welcome' : 'invitation',
    );
    final _MockAccount account = _MockAccount(
      profile: profile,
      password: password,
    );
    _accounts[key] = account;
    _currentEmail = key;
    return _resultFor(account);
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final _MockAccount? account = _accounts[_key(profile.email)];
    if (account == null) {
      throw const AuthException('Account no longer exists.');
    }
    account.profile = profile;
    return profile;
  }

  @override
  Future<InvitationPreview?> validateInvitationCode(String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (normalizeInvitationCode(code) == demoInvitationCode) {
      return demoInvitationPreview;
    }
    return null;
  }

  @override
  Future<AuthResult> submitTenantEnrollment({
    required UserProfile profile,
    required InvitationPreview preview,
    String? message,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final _MockAccount? account = _accounts[_key(profile.email)];
    if (account == null) {
      throw const AuthException('Account no longer exists.');
    }
    final TenantEnrollmentInfo enrollment = TenantEnrollmentInfo(
      propertyName: preview.propertyName,
      roomLabel: preview.roomLabel,
      groupName: preview.groupName,
      status: TenantEnrollmentStatus.pending,
      message: (message == null || message.trim().isEmpty)
          ? null
          : message.trim(),
    );
    account.enrollment = enrollment;
    account.profile = profile.copyWith(onboardingStep: 'pending');
    return AuthResult(profile: account.profile, enrollment: enrollment);
  }

  @override
  Future<void> signOut() async {
    _currentEmail = null;
  }
}
