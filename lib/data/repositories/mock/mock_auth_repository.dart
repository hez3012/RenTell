import '../../models/enrollment_request.dart';
import '../../models/invitation.dart';
import '../../models/occupancy_group.dart';
import '../../models/property.dart';
import '../../models/room.dart';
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

  void _seedDemoAccounts() {
    _accounts[_key(_db.ownerProfile.email)] = _MockAccount(
      profile: _db.ownerProfile,
      password: demoPassword,
    );
    _accounts[_key(_db.tenantProfile.email)] = _MockAccount(
      profile: _db.tenantProfile,
      password: demoPassword,
    );
    _accounts[_key(_db.additionalTenantProfile.email)] = _MockAccount(
      profile: _db.additionalTenantProfile,
      password: demoPassword,
    );
  }

  String _key(String email) => email.trim().toLowerCase();

  AuthResult _resultFor(_MockAccount account) {
    _syncEnrollment(account);
    return AuthResult(profile: account.profile, enrollment: account.enrollment);
  }

  OccupancyGroup? _groupById(String id) {
    for (final OccupancyGroup group in _db.groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  Room? _roomById(String id) {
    for (final Room room in _db.rooms) {
      if (room.id == id) return room;
    }
    return null;
  }

  Property? _propertyById(String id) {
    for (final Property property in _db.properties) {
      if (property.id == id) return property;
    }
    return null;
  }

  /// Keeps the tenant's cached enrollment state in sync with the database
  /// requests (which the Owner accepts/rejects in the mock occupancy repo).
  void _syncEnrollment(_MockAccount account) {
    final String profileId = account.profile.id;
    final List<EnrollmentRequest> requests =
        _db.enrollmentRequests
            .where((EnrollmentRequest r) => r.tenantProfileId == profileId)
            .toList()
          ..sort(
            (EnrollmentRequest a, EnrollmentRequest b) =>
                b.createdAt.compareTo(a.createdAt),
          );
    if (requests.isEmpty) {
      account.enrollment = null;
      return;
    }
    final EnrollmentRequest latest = requests.first;
    final OccupancyGroup? group = _groupById(latest.groupId);
    final Room? room = group == null ? null : _roomById(group.roomId);
    final Property? property = room == null
        ? null
        : _propertyById(room.propertyId);
    final String propertyName = property?.name ?? 'RentTell property';
    final String roomLabel = room?.label ?? '—';
    final String groupName = group?.groupName ?? 'Occupancy group';

    switch (latest.status) {
      case EnrollmentRequestStatus.accepted:
        account.enrollment = null;
        account.profile = account.profile.copyWith(
          onboardingStep: 'done',
          onboardingCompletedAt:
              account.profile.onboardingCompletedAt ?? DateTime.now(),
        );
        break;
      case EnrollmentRequestStatus.pending:
        account.enrollment = TenantEnrollmentInfo(
          propertyName: propertyName,
          roomLabel: roomLabel,
          groupName: groupName,
          status: TenantEnrollmentStatus.pending,
          message: latest.message,
        );
        break;
      case EnrollmentRequestStatus.rejected:
        account.enrollment = TenantEnrollmentInfo(
          propertyName: propertyName,
          roomLabel: roomLabel,
          groupName: groupName,
          status: TenantEnrollmentStatus.rejected,
          message: latest.message,
          rejectionReason: 'The Owner declined this request.',
        );
        break;
      case EnrollmentRequestStatus.cancelled:
        account.enrollment = TenantEnrollmentInfo(
          propertyName: propertyName,
          roomLabel: roomLabel,
          groupName: groupName,
          status: TenantEnrollmentStatus.rejected,
          message: latest.message,
          rejectionReason: 'The occupancy group was closed before your request was reviewed.',
        );
        break;
    }
  }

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
    final String normalized = normalizeInvitationCode(code);
    if (normalized.isEmpty) return null;
    final DateTime now = DateTime.now();
    for (final Invitation invitation in _db.invitations) {
      if (invitation.code != normalized ||
          invitation.status != InvitationStatus.active ||
          !invitation.expiresAt.isAfter(now)) {
        continue;
      }
      final OccupancyGroup? group = _groupById(invitation.groupId);
      if (group == null ||
          (group.status != OccupancyStatus.setup &&
              group.status != OccupancyStatus.active)) {
        continue;
      }
      final Room? room = _roomById(group.roomId);
      final Property? property = room == null
          ? null
          : _propertyById(room.propertyId);
      if (room == null ||
          property == null ||
          property.status != PropertyStatus.active ||
          room.archived) {
        continue;
      }
      return InvitationPreview(
        invitationId: invitation.id,
        propertyName: property.name,
        roomLabel: room.label,
        groupName: group.groupName,
      );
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
    final DateTime now = DateTime.now();
    final int invitationIndex = _db.invitations.indexWhere(
      (Invitation i) => i.id == preview.invitationId,
    );
    if (invitationIndex == -1) {
      throw const AuthException('Invalid or expired invitation code.');
    }
    final Invitation invitation = _db.invitations[invitationIndex];
    if (invitation.status != InvitationStatus.active ||
        !invitation.expiresAt.isAfter(now)) {
      throw const AuthException('Invalid or expired invitation code.');
    }
    final OccupancyGroup? group = _groupById(invitation.groupId);
    if (group == null ||
        (group.status != OccupancyStatus.setup &&
            group.status != OccupancyStatus.active)) {
      throw const AuthException('Invalid or expired invitation code.');
    }
    final String? trimmedMessage = (message == null || message.trim().isEmpty)
        ? null
        : message.trim();
    final UserProfile updatedProfile = profile.copyWith(
      displayName: profile.displayName.trim(),
      contactNumber: profile.contactNumber.trim(),
      onboardingStep: 'pending',
    );
    final EnrollmentRequest request = EnrollmentRequest(
      id: 'er-${now.microsecondsSinceEpoch}',
      invitationId: invitation.id,
      groupId: group.id,
      tenantProfileId: updatedProfile.id,
      tenantName: updatedProfile.displayName,
      tenantEmail: updatedProfile.email,
      message: trimmedMessage,
      status: EnrollmentRequestStatus.pending,
      createdAt: now,
    );
    _db.enrollmentRequests.add(request);
    _db.invitations[invitationIndex] = invitation.copyWith(
      status: InvitationStatus.used,
      usedAt: now,
      usedByProfileId: updatedProfile.id,
      usedByName: updatedProfile.displayName,
    );
    account.profile = updatedProfile;
    account.enrollment = TenantEnrollmentInfo(
      propertyName: preview.propertyName,
      roomLabel: preview.roomLabel,
      groupName: preview.groupName,
      status: TenantEnrollmentStatus.pending,
      message: trimmedMessage,
    );
    return AuthResult(profile: account.profile, enrollment: account.enrollment);
  }

  @override
  Stream<void> get authStateChanges => const Stream<void>.empty();

  @override
  Future<void> beginGoogleOAuth() async {}

  @override
  Future<String?> pendingAuthEmail() async {
    final String? email = _currentEmail;
    if (email == null) return null;
    return _accounts[email]?.profile.email;
  }

  @override
  Future<void> prepareRegistrationPassword(String password) async {}

  @override
  Future<void> setPendingOAuthRole(AppRole? role) async {}

  @override
  Future<AppRole?> getPendingOAuthRole() async => null;

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> resetPasswordWithOtp({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (code.trim() != '123456') {
      throw const AuthException('Invalid or expired code.');
    }
    final account = _accounts[_key(email)];
    if (account != null) {
      account.password = newPassword;
    }
  }

  @override
  Future<void> signOut() async {
    _currentEmail = null;
  }
}
