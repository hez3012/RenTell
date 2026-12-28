import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:supabase_flutter/supabase_flutter.dart'
    as sb
    show AuthException;

import '../../../core/config/app_config.dart';
import '../../models/tenant_enrollment.dart';
import '../../models/user_profile.dart';
import '../auth_repository.dart';
import 'supabase_mappers.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;
  String? _pendingInvitationCode;
  static const String _pendingOAuthRoleKey = 'rentell.pending_oauth_role';

  @override
  Future<void> setPendingOAuthRole(AppRole? role) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (role == null) {
      await prefs.remove(_pendingOAuthRoleKey);
    } else {
      await prefs.setString(_pendingOAuthRoleKey, role.name);
    }
  }

  @override
  Future<AppRole?> getPendingOAuthRole() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? value = prefs.getString(_pendingOAuthRoleKey);
    if (value == 'tenant') return AppRole.tenant;
    if (value == 'owner') return AppRole.owner;
    return null;
  }

  @override
  Stream<void> get authStateChanges => _client.auth.onAuthStateChange
      .where((AuthState state) => state.event == AuthChangeEvent.signedIn)
      .map((_) {});

  @override
  Future<AuthResult?> restoreSession() async {
    final User? user = _client.auth.currentUser;
    if (user == null) return null;
    final Map<String, dynamic>? row = mapOrNull(
      await _client.from('profiles').select().eq('id', user.id).maybeSingle(),
    );
    if (row == null) return null;
    return _resultFor(profileFromMap(row));
  }

  Future<AuthResult> _resultFor(UserProfile profile) async {
    TenantEnrollmentInfo? enrollment;
    if (profile.isTenant && !profile.onboardingCompleted) {
      enrollment = await _loadEnrollment();
    }
    return AuthResult(profile: profile, enrollment: enrollment);
  }

  Future<TenantEnrollmentInfo?> _loadEnrollment() async {
    final dynamic raw = await _client.rpc('get_my_tenant_enrollment');
    final Map<String, dynamic>? info = mapOrNull(raw);
    if (info == null) return null;
    final String status = (info['status'] ?? 'pending') as String;
    if (status == 'accepted') return null;
    return TenantEnrollmentInfo(
      propertyName: (info['property_name'] ?? 'Property') as String,
      roomLabel: (info['room_label'] ?? 'Room') as String,
      groupName: (info['group_name'] ?? 'Occupancy group') as String,
      status: status == 'rejected'
          ? TenantEnrollmentStatus.rejected
          : TenantEnrollmentStatus.pending,
      message: stringOrNull(info['message']),
      rejectionReason: stringOrNull(info['rejection_reason']),
    );
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on sb.AuthException catch (error) {
      throw AuthException(error.message);
    }
    final User? user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Incorrect email or password.');
    }
    final Map<String, dynamic>? row = mapOrNull(
      await _client.from('profiles').select().eq('id', user.id).maybeSingle(),
    );
    if (row == null) {
      await _client.auth.signOut();
      throw const AuthException(
        'This account has not completed RenTell registration.',
      );
    }
    return await _resultFor(profileFromMap(row));
  }

  @override
  Future<AuthResult> signInDemo(AppRole role) async {
    throw const AuthException(
      'Demo quick access is disabled in live mode. Sign in with your RenTell account.',
    );
  }

  @override
  Future<void> beginGoogleOAuth() async {
    try {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: AppConfig.oauthRedirectUrl,
        queryParams: const <String, String>{'prompt': 'select_account'},
      );
    } on sb.AuthException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<String?> pendingAuthEmail() async {
    return _client.auth.currentUser?.email;
  }

  @override
  Future<void> prepareRegistrationPassword(String password) async {
    if (_client.auth.currentUser == null) {
      throw const AuthException(
        'Your Google sign-in expired. Go back and continue with Google again.',
      );
    }
    try {
      await _client.auth.updateUser(UserAttributes(password: password));
    } on sb.AuthException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<AuthResult> register({
    required AppRole role,
    required String email,
    required String password,
    required String displayName,
    required String contactNumber,
  }) async {
    // In live mode the Supabase Auth account is created by the Google OAuth
    // browser flow, and the RenTell password is set on the password screen.
    // This method finalizes the protected RenTell profile through the RPC.
    if (_client.auth.currentUser == null) {
      // Fallback for environments without OAuth (e.g. manual QA): create an
      // email/password auth user, then finalize the profile below.
      try {
        await _client.auth.signUp(email: email.trim(), password: password);
      } on sb.AuthException catch (error) {
        throw AuthException(error.message);
      }
    }
    try {
      final dynamic raw = await _client.rpc(
        'complete_registration',
        params: <String, dynamic>{
          'p_role': role.name,
          'p_display_name': displayName.trim(),
          'p_contact_number': contactNumber.trim(),
        },
      );
      final UserProfile profile = profileFromMap(mapOf(raw));
      await setPendingOAuthRole(null);
      return await _resultFor(profile);
    } on PostgrestException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    final Map<String, dynamic> updates = <String, dynamic>{
      'display_name': profile.displayName.trim(),
      'contact_number': profile.contactNumber.trim(),
    };
    if (profile.photoPath != null) {
      updates['photo_path'] = profile.photoPath;
    }
    if (profile.onboardingStep != null) {
      updates['onboarding_step'] = profile.onboardingStep;
    }
    if (profile.onboardingCompletedAt != null) {
      updates['onboarding_completed_at'] = profile.onboardingCompletedAt!
          .toUtc()
          .toIso8601String();
    }
    try {
      final Map<String, dynamic> row = mapOf(
        await _client
            .from('profiles')
            .update(updates)
            .eq('id', profile.id)
            .select()
            .single(),
      );
      return profileFromMap(row);
    } on PostgrestException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<InvitationPreview?> validateInvitationCode(String code) async {
    final String normalized = normalizeInvitationCode(code);
    try {
      final dynamic raw = await _client.rpc(
        'validate_invitation_code',
        params: <String, dynamic>{'p_code': normalized},
      );
      final Map<String, dynamic>? preview = mapOrNull(raw);
      if (preview == null) {
        _pendingInvitationCode = null;
        return null;
      }
      _pendingInvitationCode = normalized;
      return InvitationPreview(
        invitationId: preview['invitation_id'] as String,
        propertyName: (preview['property_name'] ?? 'Property') as String,
        roomLabel: (preview['room_label'] ?? 'Room') as String,
        groupName: (preview['group_name'] ?? 'Occupancy group') as String,
      );
    } on PostgrestException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<AuthResult> submitTenantEnrollment({
    required UserProfile profile,
    required InvitationPreview preview,
    String? message,
  }) async {
    final String? code = _pendingInvitationCode;
    if (code == null) {
      throw const AuthException('Invitation is no longer valid.');
    }
    try {
      // Only update fields the Tenant can edit here; never clobber
      // onboarding_completed_at with a stale cached profile.
      final Map<String, dynamic> row = mapOf(
        await _client
            .from('profiles')
            .update(<String, dynamic>{
              'display_name': profile.displayName.trim(),
              'contact_number': profile.contactNumber.trim(),
            })
            .eq('id', profile.id)
            .select()
            .single(),
      );
      final UserProfile updated = profileFromMap(row);
      await _client.rpc(
        'redeem_invitation',
        params: <String, dynamic>{
          'p_code': code,
          'p_message': (message ?? '').trim().isEmpty ? null : message!.trim(),
        },
      );
      _pendingInvitationCode = null;
      return await _resultFor(updated);
    } on PostgrestException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on sb.AuthException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<void> resetPasswordWithOtp({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _client.auth.verifyOTP(
        type: OtpType.recovery,
        email: email.trim(),
        token: code.trim(),
      );
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      await _client.auth.signOut(scope: SignOutScope.global);
    } on sb.AuthException catch (_) {
      throw const AuthException('Invalid or expired code.');
    }
  }

  @override
  Future<void> signOut() async {
    _pendingInvitationCode = null;
    await setPendingOAuthRole(null);
    await _client.auth.signOut();
  }
}
