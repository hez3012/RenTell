import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/data/models/tenant_enrollment.dart';
import 'package:rentell/data/models/user_profile.dart';
import 'package:rentell/data/repositories/auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';

void main() {
  group('MockAuthRepository', () {
    late MockAuthRepository repo;

    setUp(() {
      repo = MockAuthRepository(MockDatabase());
    });

    test(
      'demo login works for owner and tenant, rejects wrong password',
      () async {
        final AuthResult owner = await repo.login(
          email: 'nena.reyes@gmail.com',
          password: MockAuthRepository.demoPassword,
        );
        expect(owner.profile.role, AppRole.owner);
        expect(owner.profile.onboardingCompleted, isTrue);

        final AuthResult tenant = await repo.login(
          email: 'MIKA.SANTOS@gmail.com',
          password: MockAuthRepository.demoPassword,
        );
        expect(tenant.profile.role, AppRole.tenant);
        expect(tenant.profile.onboardingCompleted, isTrue);

        expect(
          () => repo.login(
            email: 'nena.reyes@gmail.com',
            password: 'wrong-password',
          ),
          throwsA(isA<AuthException>()),
        );
      },
    );

    test(
      'tenant registration, invitation validation, and enrollment flow',
      () async {
        final AuthResult registered = await repo.register(
          role: AppRole.tenant,
          email: 'tenant.reg@gmail.com',
          password: 'Rentell123!',
          displayName: 'New Tenant',
          contactNumber: '09180000000',
        );
        expect(registered.profile.role, AppRole.tenant);
        expect(registered.profile.onboardingCompleted, isFalse);
        expect(registered.enrollment, isNull);

        // Already registered -> error
        expect(
          () => repo.register(
            role: AppRole.tenant,
            email: 'tenant.reg@gmail.com',
            password: 'Rentell123!',
            displayName: 'Duplicate',
            contactNumber: '09180000000',
          ),
          throwsA(isA<AuthException>()),
        );

        // Invalid code
        expect(await repo.validateInvitationCode('WRONG123'), isNull);

        // Valid code is case-insensitive and ignores spaces/dashes
        final InvitationPreview? preview = await repo.validateInvitationCode(
          'k7m4-p9qx',
        );
        expect(preview, isNotNull);
        expect(preview!.groupName, 'Santos Family');
        expect(preview.roomLabel, 'Room 101');

        final AuthResult result = await repo.submitTenantEnrollment(
          profile: registered.profile.copyWith(
            displayName: 'New Tenant',
            contactNumber: '09180000000',
          ),
          preview: preview,
          message: 'Joining my cousin.',
        );
        expect(result.enrollment?.status, TenantEnrollmentStatus.pending);
        expect(result.enrollment?.propertyName, 'Reyes Boarding House');
        expect(result.profile.onboardingStep, 'pending');

        // Pending state survives sign out + login
        await repo.signOut();
        final AuthResult loggedIn = await repo.login(
          email: 'tenant.reg@gmail.com',
          password: 'Rentell123!',
        );
        expect(loggedIn.enrollment?.status, TenantEnrollmentStatus.pending);
      },
    );

    test('owner registration starts with incomplete onboarding', () async {
      final AuthResult registered = await repo.register(
        role: AppRole.owner,
        email: 'owner.reg@gmail.com',
        password: 'Rentell123!',
        displayName: 'New Owner',
        contactNumber: '09170000000',
      );
      expect(registered.profile.role, AppRole.owner);
      expect(registered.profile.onboardingCompleted, isFalse);
      expect(registered.profile.onboardingStep, 'welcome');

      final UserProfile done = await repo.updateProfile(
        registered.profile.copyWith(
          onboardingStep: 'done',
          onboardingCompletedAt: DateTime(2026, 12, 28),
        ),
      );
      expect(done.onboardingCompleted, isTrue);
    });
  });
}
