import '../models/user_profile.dart';

abstract class AuthRepository {
  Future<UserProfile?> restoreSession();

  /// Temporary mock entry point for the frontend-first phase.
  /// Real Supabase Auth (OAuth browser flow + password) replaces this later.
  Future<UserProfile> signInDemo(AppRole role);

  Future<void> signOut();
}
