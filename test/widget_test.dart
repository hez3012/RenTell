import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/app/app.dart';
import 'package:rentell/app/state/app_session.dart';
import 'package:rentell/core/theme/app_colors.dart';
import 'package:rentell/core/theme/app_theme.dart';
import 'package:rentell/core/widgets/app_button.dart';
import 'package:rentell/core/widgets/status_pill.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';
import 'package:rentell/features/splash/splash_screen.dart';

Future<({MockDatabase db, AppSession session})> _pumpApp(
  WidgetTester tester,
) async {
  final MockDatabase db = MockDatabase();
  final AppSession session = AppSession(authRepository: MockAuthRepository(db));
  session.bootstrap();
  await tester.pumpWidget(RenTellApp(session: session, database: db));
  return (db: db, session: session);
}

void main() {
  testWidgets('splash then welcome screen after bootstrap', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('GET STARTED AS'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('Tenant'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('login with demo owner opens the owner dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.ensureVisible(find.text('Owner demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Owner demo'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('OWNER DASHBOARD'), findsOneWidget);
    expect(find.text('Pending move-out requests'), findsOneWidget);
  });

  testWidgets('login with demo tenant opens the tenant dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('Tenant demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tenant demo'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('TENANT DASHBOARD'), findsOneWidget);
    expect(find.text('SHARED BALANCE'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
  });

  testWidgets('owner registration + onboarding wizard reaches dashboard', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    // Welcome -> Owner registration
    await tester.tap(find.text('Owner'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Create an Owner account'), findsOneWidget);

    // Continue with Google (mock sheet) -> Continue
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Sign in with Google'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    // Create password
    expect(find.text('Create your RenTell password'), findsOneWidget);
    final Finder passwordFields = find.byType(TextField);
    await tester.enterText(passwordFields.at(0), 'Rentell123!');
    await tester.enterText(passwordFields.at(1), 'Rentell123!');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    // Profile setup
    expect(find.text('Complete your profile'), findsOneWidget);
    final Finder profileFields = find.byType(TextField);
    await tester.enterText(profileFields.at(0), 'Test Owner');
    await tester.enterText(profileFields.at(1), '09171234567');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    // Onboarding step 1 -> property -> room -> finish
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await tester.ensureVisible(find.text('Start setup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start setup'));
    await tester.pumpAndSettle();

    expect(find.text('Step 2 of 4'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Test Boarding House');
    await tester.enterText(find.byType(TextField).at(1), '123 Test Street');
    await tester.pump();
    await tester.ensureVisible(find.text('Save & continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 350));

    expect(find.text('Step 3 of 4'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Room 101');
    await tester.pump();
    await tester.ensureVisible(find.text('Save & finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & finish'));
    await tester.pumpAndSettle(const Duration(milliseconds: 350));

    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(find.text('Test Boarding House'), findsOneWidget);
    await tester.ensureVisible(find.text('Go to Dashboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to Dashboard'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    expect(find.text('OWNER DASHBOARD'), findsOneWidget);
    expect(find.text('Pending move-out requests'), findsOneWidget);
  });

  testWidgets('tenant registration + invitation leads to pending status', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Tenant'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Create a Tenant account'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    expect(find.text('Create your RenTell password'), findsOneWidget);
    final Finder passwordFields = find.byType(TextField);
    await tester.enterText(passwordFields.at(0), 'Rentell123!');
    await tester.enterText(passwordFields.at(1), 'Rentell123!');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Complete your profile'), findsOneWidget);
    final Finder profileFields = find.byType(TextField);
    await tester.enterText(profileFields.at(0), 'New Tenant');
    await tester.enterText(profileFields.at(1), '09181234567');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    // Invitation screen: invalid code first
    expect(find.text('Join your household'), findsOneWidget);
    final Finder joinFields = find.byType(TextField);
    await tester.enterText(joinFields.at(0), 'WRONG123');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));
    expect(find.text('Invalid or expired invitation code.'), findsOneWidget);

    // Valid code (lowercase with dash is normalized)
    await tester.enterText(joinFields.at(0), 'k7m4-p9qx');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle(const Duration(milliseconds: 250));

    expect(find.text('Confirm your tenancy'), findsOneWidget);
    expect(find.text('Santos Family'), findsOneWidget);

    await tester.ensureVisible(find.text('Submit enrollment request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit enrollment request'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));

    expect(find.text('Waiting for Owner verification'), findsOneWidget);
    expect(find.text('Pending Review'), findsOneWidget);
  });

  testWidgets('owner navigates properties -> room -> occupancy group', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('Owner demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Owner demo'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    // Bottom nav Properties icon (unselected: outlined apartment icon).
    await tester.tap(find.byIcon(Icons.apartment_outlined).last);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Reyes Boarding House'), findsOneWidget);

    await tester.tap(find.text('Reyes Boarding House'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Rooms (3)'), findsOneWidget);

    await tester.tap(find.text('Room 101'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Santos Family'), findsOneWidget);
    expect(find.text('Open occupancy group'), findsOneWidget);

    await tester.ensureVisible(find.text('Open occupancy group'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open occupancy group'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Members (2)'), findsOneWidget);
    expect(find.text('Mika Santos'), findsOneWidget);
    expect(find.text('Jomar Santos'), findsOneWidget);
    expect(find.text('K7M4-P9QX'), findsOneWidget);
    expect(find.text('Enrollment requests (0 pending)'), findsOneWidget);
  });

  testWidgets('status pill renders its label', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatusPill(label: 'Overdue', tone: StatusTone.danger),
        ),
      ),
    );
    expect(find.text('Overdue'), findsOneWidget);
  });

  testWidgets('loading button blocks taps and shows progress', (
    WidgetTester tester,
  ) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppButton(
            label: 'Save',
            isLoading: true,
            onPressed: () => tapped = true,
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Save'));
    expect(tapped, isFalse);
    expect(AppColors.limeNeon, const Color(0xFF8FD728));
  });
}
