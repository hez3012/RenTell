import '../../models/user_profile.dart';
import '../auth_repository.dart';
import 'mock_database.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._db);

  final MockDatabase _db;
  UserProfile? _current;

  @override
  Future<UserProfile?> restoreSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return _current;
  }

  @override
  Future<UserProfile> signInDemo(AppRole role) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _current = role == AppRole.owner ? _db.ownerProfile : _db.tenantProfile;
    return _current!;
  }

  @override
  Future<void> signOut() async {
    _current = null;
  }
}
