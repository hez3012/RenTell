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

  /// Emits when an external auth flow (e.g. Google OAuth browser callback)
  /// produces a new session. Mock mode exposes an empty stream.
  Stream<void> get authStateChanges;

  /// Opens the Google OAuth browser flow (Supabase OAuth / PKCE).
  Future<void> beginGoogleOAuth();

  /// Returns the signed-in auth email before a RenTell profile exists
  /// (used to continue Google OAuth registration).
  Future<String?> pendingAuthEmail();

  /// Sets the RenTell password for the current OAuth session before profile
  /// completion. Mock mode simply stores it in the session draft.
  Future<void> prepareRegistrationPassword(String password);

  /// Persists the role chosen before an external OAuth registration flow so
  /// the flow can resume after Android recreates the app on callback.
  Future<void> setPendingOAuthRole(AppRole? role);

  Future<AppRole?> getPendingOAuthRole();

  /// Starts the email OTP password recovery flow (generic response).
  Future<void> requestPasswordReset(String email);

  /// Verifies the recovery OTP, sets the new password, and revokes sessions.
  Future<void> resetPasswordWithOtp({
    required String email,
    required String code,
    required String newPassword,
  });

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
