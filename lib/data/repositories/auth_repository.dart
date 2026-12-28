import '../models/tenant_enrollment.dart';
import '../models/user_profile.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthResult {
  const AuthResult({required this.profile, this.enrollment});

  final UserProfile profile;
  final TenantEnrollmentInfo? enrollment;
}

abstract class AuthRepository {
  Future<AuthResult?> restoreSession();

  Future<AuthResult> login({required String email, required String password});

  /// Temporary mock entry point for quick demos; removed once Supabase Auth
  /// (Google OAuth browser flow + email/password) is integrated.
  Future<AuthResult> signInDemo(AppRole role);

  /// Mock registration after Google OAuth + RenTell password + profile.
  Future<AuthResult> register({
    required AppRole role,
    required String email,
    required String password,
    required String displayName,
    required String contactNumber,
  });

  Future<UserProfile> updateProfile(UserProfile profile);

  Future<InvitationPreview?> validateInvitationCode(String code);

  Future<AuthResult> submitTenantEnrollment({
    required UserProfile profile,
    required InvitationPreview preview,
    String? message,
  });

  Future<void> signOut();
}
