import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/data/models/enrollment_request.dart';
import 'package:rentell/data/models/occupancy_group.dart';
import 'package:rentell/data/models/room.dart';
import 'package:rentell/data/models/user_profile.dart';
import 'package:rentell/data/repositories/auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';
import 'package:rentell/data/repositories/mock/mock_occupancy_repository.dart';
import 'package:rentell/data/repositories/mock/mock_property_repository.dart';
import 'package:rentell/data/repositories/repository_exception.dart';

void main() {
  group('Owner property / room / occupancy mock flows', () {
    late MockDatabase db;
    late MockAuthRepository authRepo;
    late MockPropertyRepository propertyRepo;
    late MockOccupancyRepository occupancyRepo;

    setUp(() {
      db = MockDatabase();
      authRepo = MockAuthRepository(db);
      propertyRepo = MockPropertyRepository(db);
      occupancyRepo = MockOccupancyRepository(db);
    });

    test('setup group -> invitation -> tenant enrollment -> Owner accept activates group', () async {
      // Seeded setup group g3 (Lim Family, Room 204) has an active invitation.
      expect(db.invitations.any((i) => i.code == 'H8N3T6W2'), isTrue);

      // Tenant registers and redeems the setup-group invitation.
      final AuthResult registered = await authRepo.register(
        role: AppRole.tenant,
        email: 'new.lim@gmail.com',
        password: 'Rentell123!',
        displayName: 'New Lim Tenant',
        contactNumber: '09181231234',
      );
      final preview = await authRepo.validateInvitationCode('h8n3-t6w2');
      expect(preview, isNotNull);
      expect(preview!.groupName, 'Lim Family');
      expect(preview.roomLabel, 'Room 204');

      await authRepo.submitTenantEnrollment(
        profile: registered.profile,
        preview: preview,
      );
      expect(db.enrollmentRequests.length, 1);
      expect(
        db.enrollmentRequests.first.status,
        EnrollmentRequestStatus.pending,
      );
      // Invitation is consumed on submission.
      expect(
        db.invitations.firstWhere((i) => i.code == 'H8N3T6W2').status.name,
        'used',
      );

      // Owner (via mock occupancy repo) accepts the request.
      final List<EnrollmentRequest> requests = await occupancyRepo
          .getEnrollmentRequestsForGroup('g3');
      expect(requests, hasLength(1));
      await occupancyRepo.reviewEnrollmentRequest(
        requests.first.id,
        accept: true,
      );

      final OccupancyGroup group = (await occupancyRepo.getGroupById('g3'))!;
      expect(group.status, OccupancyStatus.active);
      final Room room = (await propertyRepo.getRoom('r204'))!;
      expect(room.availability, RoomAvailability.occupied);
      final members = await occupancyRepo.getMembersForGroup('g3');
      expect(members, hasLength(1));
      expect(members.first.displayName, 'New Lim Tenant');
      expect(members.first.membershipType.name, 'designated');

      // Tenant logging in again is now an active tenant.
      await authRepo.signOut();
      final AuthResult loggedIn = await authRepo.login(
        email: 'new.lim@gmail.com',
        password: 'Rentell123!',
      );
      expect(loggedIn.enrollment, isNull);
      expect(loggedIn.profile.onboardingCompleted, isTrue);
      final activeGroup = await occupancyRepo.getActiveGroupForTenant(
        loggedIn.profile.id,
      );
      expect(activeGroup?.id, 'g3');
    });

    test('setup-group regenerate revokes the old active code; generate creates 8-char unique code', () async {
      final invitation = await occupancyRepo.generateInvitation('g3');
      expect(invitation.code.length, 8);
      expect(invitation.status.name, 'active');
      // Only one active invite remains for a setup group.
      final invites = await occupancyRepo.getInvitationsForGroup('g3');
      final active = invites.where((i) => i.status.name == 'active').toList();
      expect(active, hasLength(1));
      expect(active.first.code, invitation.code);
      // Old seeded code should no longer validate.
      expect(await authRepo.validateInvitationCode('H8N3T6W2'), isNull);
    });

    test('property and room archive/delete guard rails', () async {
      // p1 has active groups -> cannot archive.
      expect(
        () => propertyRepo.archiveProperty('p1'),
        throwsA(isA<RepositoryException>()),
      );
      // r204 has a setup group -> cannot archive.
      expect(
        () => propertyRepo.archiveRoom('r204'),
        throwsA(isA<RepositoryException>()),
      );
      // rB is vacant and has no history -> archive, then restore.
      await propertyRepo.archiveRoom('rB');
      expect((await propertyRepo.getRoom('rB'))!.archived, isTrue);
      await propertyRepo.restoreRoom('rB');
      expect((await propertyRepo.getRoom('rB'))!.archived, isFalse);
      // Room with history cannot be deleted.
      expect(
        () => propertyRepo.deleteEmptyRoom('r101'),
        throwsA(isA<RepositoryException>()),
      );

      // Owner creates a new property + room; duplicate room label rejected.
      final property = await propertyRepo.createProperty(
        ownerId: 'owner-1',
        name: 'Test Property',
        address: 'Test Address',
      );
      await propertyRepo.createRoom(propertyId: property.id, label: 'Room 1');
      expect(
        () =>
            propertyRepo.createRoom(propertyId: property.id, label: ' room 1 '),
        throwsA(isA<RepositoryException>()),
      );
      // Property with rooms cannot be deleted, but can be archived when all rooms vacant.
      expect(
        () => propertyRepo.deleteEmptyProperty(property.id),
        throwsA(isA<RepositoryException>()),
      );
      await propertyRepo.archiveProperty(property.id);
      expect((await propertyRepo.getProperty(property.id))!.isActive, isFalse);
      // Creating a room in an archived property is blocked.
      expect(
        () => propertyRepo.createRoom(propertyId: property.id, label: 'Room 2'),
        throwsA(isA<RepositoryException>()),
      );
    });

    test(
      'creating a setup group reserves a vacant room and blocks a second group',
      () async {
        final group = await occupancyRepo.createOccupancyGroup(
          roomId: 'rB',
          groupName: 'New Household',
          monthlyRentCentavos: 250000,
          dueDay: 31,
        );
        expect(group.status, OccupancyStatus.setup);
        expect(
          (await propertyRepo.getRoom('rB'))!.availability,
          RoomAvailability.reserved,
        );
        expect(
          () => occupancyRepo.createOccupancyGroup(
            roomId: 'rB',
            groupName: 'Another Household',
            monthlyRentCentavos: 250000,
            dueDay: 5,
          ),
          throwsA(isA<RepositoryException>()),
        );
        // Cancel setup releases the room and revokes invitations.
        await occupancyRepo.generateInvitation(group.id);
        await occupancyRepo.cancelGroupSetup(group.id);
        expect(
          (await occupancyRepo.getGroupById(group.id))!.status,
          OccupancyStatus.cancelled,
        );
        expect(
          (await propertyRepo.getRoom('rB'))!.availability,
          RoomAvailability.vacant,
        );
        final invites = await occupancyRepo.getInvitationsForGroup(group.id);
        expect(invites.any((i) => i.status.name == 'active'), isFalse);
      },
    );
  });
}
