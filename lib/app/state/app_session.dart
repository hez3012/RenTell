import 'package:flutter/foundation.dart';

import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';

/// Holds the current signed-in profile and orchestrates auth state changes.
class AppSession extends ChangeNotifier {
  AppSession({required this.authRepository});

  final AuthRepository authRepository;

  UserProfile? _profile;
  bool _initializing = true;

  UserProfile? get profile => _profile;
  bool get initializing => _initializing;
  bool get isAuthenticated => _profile != null;

  Future<void> bootstrap() async {
    _initializing = true;
    notifyListeners();
    try {
      _profile = await authRepository.restoreSession();
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> signInDemo(AppRole role) async {
    _profile = await authRepository.signInDemo(role);
    notifyListeners();
  }

  Future<void> signOut() async {
    await authRepository.signOut();
    _profile = null;
    notifyListeners();
  }
}
