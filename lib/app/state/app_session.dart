import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/tenant_enrollment.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';

/// Holds the current signed-in profile, mock registration draft, tenant
/// invitation preview, and enrollment state.
class AppSession extends ChangeNotifier {
  AppSession({required this.authRepository, this.demoMode = true}) {
    _authSubscription = authRepository.authStateChanges.listen(
      (_) => _handleExternalAuth(),
    );
  }

  final AuthRepository authRepository;
  final bool demoMode;
  StreamSubscription<void>? _authSubscription;

  UserProfile? _profile;
  bool _initializing = true;
  TenantEnrollmentInfo? _enrollment;
  InvitationPreview? _invitationPreview;

  AppRole? _draftRole;
  String? _draftEmail;
  String? _draftPassword;

  UserProfile? get profile => _profile;
  bool get initializing => _initializing;
  bool get isAuthenticated => _profile != null;
  TenantEnrollmentInfo? get enrollment => _enrollment;
  InvitationPreview? get invitationPreview => _invitationPreview;
  AppRole? get draftRole => _draftRole;
  String? get draftEmail => _draftEmail;
  String? get draftPassword => _draftPassword;

  Future<void> bootstrap() async {
    _initializing = true;
    notifyListeners();
    try {
      final AuthResult? restored = await authRepository.restoreSession();
      _profile = restored?.profile;
      _enrollment = restored?.enrollment;
      if (_profile == null) {
        // Cold start on an OAuth return deep link: restore the role chosen
        // before the browser opened and continue registration.
        final String? pendingEmail = await authRepository.pendingAuthEmail();
        if (pendingEmail != null) {
          final AppRole? pendingRole = await authRepository
              .getPendingOAuthRole();
          if (pendingRole != null) {
            _draftRole = pendingRole;
            _draftEmail = pendingEmail;
            _draftPassword = null;
          }
        }
      } else {
        await authRepository.setPendingOAuthRole(null);
      }
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  /// Silently reloads the signed-in profile and enrollment state (used when
  /// the app returns to the foreground, e.g. after the Owner accepts a Tenant).
  Future<void> refreshSession() async {
    if (_profile == null || _initializing) return;
    try {
      final AuthResult? restored = await authRepository.restoreSession();
      if (restored == null) return;
      _profile = restored.profile;
      _enrollment = restored.enrollment;
      notifyListeners();
    } catch (_) {
      // Keep the current session if a background refresh fails temporarily.
    }
  }

  Future<void> login({required String email, required String password}) async {
    final AuthResult result = await authRepository.login(
      email: email,
      password: password,
    );
    _profile = result.profile;
    _enrollment = result.enrollment;
    notifyListeners();
  }

  Future<void> signInDemo(AppRole role) async {
    final AuthResult result = await authRepository.signInDemo(role);
    _profile = result.profile;
    _enrollment = result.enrollment;
    notifyListeners();
  }

  Future<void> _handleExternalAuth() async {
    if (_profile != null) return;
    AppRole? role = _draftRole;
    role ??= await authRepository.getPendingOAuthRole();
    if (role == null) return;
    final String? email = await authRepository.pendingAuthEmail();
    if (email == null || _profile != null) return;
    if (_draftRole != role || _draftEmail != email) {
      _draftRole = role;
      _draftEmail = email;
      _draftPassword = null;
      notifyListeners();
    }
  }

  /// Starts the live Google OAuth browser flow and remembers the chosen role
  /// until the deep-link callback establishes the Auth session.
  Future<void> startGoogleOAuth(AppRole role) async {
    await authRepository.setPendingOAuthRole(role);
    _draftRole = role;
    _draftEmail = null;
    _draftPassword = null;
    notifyListeners();
    try {
      await authRepository.beginGoogleOAuth();
      // If a previous Google session still exists without a RenTell profile,
      // reuse it so the registration steps can continue immediately.
      final String? existingEmail = await authRepository.pendingAuthEmail();
      if (existingEmail != null && _profile == null && _draftRole == role) {
        _draftEmail = existingEmail;
        notifyListeners();
      }
    } catch (_) {
      await authRepository.setPendingOAuthRole(null);
      _draftRole = null;
      _draftEmail = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> prepareRegistrationPassword(String password) async {
    await authRepository.prepareRegistrationPassword(password);
    _draftPassword = password;
    notifyListeners();
  }

  // ---- Registration draft (mock) ----

  String mockEmailForRole(AppRole role) =>
      role == AppRole.owner ? 'owner.reg@gmail.com' : 'tenant.reg@gmail.com';

  void startRegistration(AppRole role) {
    _draftRole = role;
    _draftEmail = mockEmailForRole(role);
    _draftPassword = null;
    notifyListeners();
  }

  void setDraftPassword(String password) {
    _draftPassword = password;
  }

  void cancelRegistration() {
    _draftRole = null;
    _draftEmail = null;
    _draftPassword = null;
    unawaited(authRepository.setPendingOAuthRole(null));
  }

  Future<void> completeRegistration({
    required String displayName,
    required String contactNumber,
  }) async {
    final AppRole role = _draftRole!;
    final AuthResult result = await authRepository.register(
      role: role,
      email: _draftEmail!,
      password: _draftPassword!,
      displayName: displayName,
      contactNumber: contactNumber,
    );
    _profile = result.profile;
    _enrollment = result.enrollment;
    cancelRegistration();
    notifyListeners();
  }

  // ---- Owner onboarding ----

  Future<void> saveOnboardingStep(String step) async {
    final UserProfile? current = _profile;
    if (current == null) return;
    _profile = await authRepository.updateProfile(
      current.copyWith(onboardingStep: step),
    );
    notifyListeners();
  }

  Future<void> completeOwnerOnboarding() async {
    final UserProfile? current = _profile;
    if (current == null) return;
    _profile = await authRepository.updateProfile(
      current.copyWith(
        onboardingStep: 'done',
        onboardingCompletedAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  // ---- Tenant invitation / enrollment (mock) ----

  Future<InvitationPreview?> validateInvitationCode(String code) async {
    final InvitationPreview? preview = await authRepository
        .validateInvitationCode(code);
    _invitationPreview = preview;
    notifyListeners();
    return preview;
  }

  void clearInvitationPreview() {
    _invitationPreview = null;
    notifyListeners();
  }

  Future<void> submitEnrollment({
    required String displayName,
    required String contactNumber,
    String? message,
  }) async {
    final UserProfile? current = _profile;
    final InvitationPreview? preview = _invitationPreview;
    if (current == null || preview == null) {
      throw const AuthException('Invitation is no longer valid.');
    }
    final AuthResult result = await authRepository.submitTenantEnrollment(
      profile: current.copyWith(
        displayName: displayName,
        contactNumber: contactNumber,
      ),
      preview: preview,
      message: message,
    );
    _profile = result.profile;
    _enrollment = result.enrollment;
    _invitationPreview = null;
    notifyListeners();
  }

  Future<void> updateProfile({
    required String displayName,
    required String contactNumber,
  }) async {
    final UserProfile? current = _profile;
    if (current == null) return;
    final UserProfile updated = current.copyWith(
      displayName: displayName.trim(),
      contactNumber: contactNumber.trim(),
    );
    _profile = await authRepository.updateProfile(updated);
    notifyListeners();
  }

  Future<void> signOut() async {
    await authRepository.signOut();
    _profile = null;
    _enrollment = null;
    _invitationPreview = null;
    cancelRegistration();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
