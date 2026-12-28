import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/app/app.dart';
import 'package:rentell/app/state/app_session.dart';
import 'package:rentell/core/widgets/billing_period_card.dart';
import 'package:rentell/data/models/incident.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';

Future<void> _pumpOwnerDemo(WidgetTester tester) async {
  final MockDatabase db = MockDatabase();
  final AppSession session = AppSession(authRepository: MockAuthRepository(db));
  session.bootstrap();
  await tester.pumpWidget(RenTellApp(session: session, database: db));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.ensureVisible(find.text('Owner demo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Owner demo'));
  await tester.pumpAndSettle(const Duration(milliseconds: 300));
  expect(find.text('OWNER DASHBOARD'), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Back'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.grid_view_outlined).last);
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  expect(find.text('More'), findsWidgets);
}

Future<void> _openGroup101(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.apartment_outlined).last);
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.tap(find.text('Reyes Boarding House'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.tap(find.text('Room 101'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.ensureVisible(find.text('Open occupancy group'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open occupancy group'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  expect(find.text('Members (2)'), findsOneWidget);
}

void main() {
  testWidgets('owner records, voids, and replaces a payment from the ledger', (
    WidgetTester tester,
  ) async {
    await _pumpOwnerDemo(tester);

    await tester.tap(find.byIcon(Icons.payments_outlined).last);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('OUTSTANDING BALANCE'), findsOneWidget);

    await tester.tap(find.byType(BillingPeriodCard).first);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Billing period'), findsOneWidget);
    expect(find.text('Record payment'), findsOneWidget);
    expect(find.text('Partially Paid'), findsOneWidget);

    // Record the remaining ₱1,500.00 for bp1 (Santos Family, December 2026).
    await _tapVisible(tester, find.text('Record payment'));
    expect(find.text('Record payment'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1500');
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Review payment'));

    expect(find.text('Confirm payment'), findsWidgets);
    expect(find.text('New balance'), findsOneWidget);
    expect(find.text('₱0.00'), findsOneWidget);
    await tester.tap(find.text('Confirm payment').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Fully Paid'), findsOneWidget);
    expect(
      find.text('This billing period is fully paid. Reminders are skipped.'),
      findsOneWidget,
    );
    expect(find.text('Record payment'), findsNothing);

    // Void the newest payment (top of the ledger).
    await _tapVisible(tester, find.text('Void payment').first);
    expect(find.text('Void this payment?'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Recorded twice',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Void payment'),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Voided'), findsOneWidget);
    expect(find.text('Partially Paid'), findsOneWidget);
    expect(find.text('Record replacement'), findsOneWidget);

    // Let the "payment voided" snackbar dismiss so it no longer overlays the
    // bottom action button, then record the replacement.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await _tapVisible(tester, find.text('Record replacement'));
    expect(find.text('Record replacement'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1500');
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Review payment'));
    await tester.tap(find.text('Confirm payment').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Fully Paid'), findsOneWidget);
    expect(find.text('Replaced'), findsOneWidget);
    expect(find.text('Replacement for a voided transaction.'), findsOneWidget);
    expect(find.text('Recorded'), findsNWidgets(2));
  });

  testWidgets('owner navigates all Batch 2 More-hub screens', (
    WidgetTester tester,
  ) async {
    await _pumpOwnerDemo(tester);
    await _openMore(tester);

    // ---- Move-out requests: approve pending request ----
    await _tapVisible(tester, find.text('Move-out requests'));
    expect(find.text('Jomar Santos'), findsOneWidget);
    expect(find.text('Ana Dela Cruz'), findsOneWidget);
    await _tapVisible(tester, find.text('Jomar Santos'));
    expect(find.text('Move-out request'), findsOneWidget);
    expect(find.text('Pending Review'), findsOneWidget);
    await _tapVisible(tester, find.text('Approve request'));
    expect(find.text('Approve move-out request'), findsOneWidget);
    await _tapVisible(tester, find.text('Approve'));
    expect(find.text('Approved – Scheduled'), findsOneWidget);
    expect(find.text('Cancel approved request'), findsOneWidget);
    await _back(tester);
    await _back(tester);

    // ---- Incidents: submit a new report ----
    await _tapVisible(tester, find.text('Incidents'));
    expect(find.text('Leaking faucet in the comfort room.'), findsOneWidget);
    await _tapVisible(tester, find.text('Report an incident'));
    expect(find.text('Report an incident'), findsOneWidget);
    await _tapVisible(tester, find.byType(DropdownButton<IncidentCategory>));
    await tester.tap(find.text('Maintenance / Repair').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(1),
      'Broken light in the hallway.',
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Submit report'));
    expect(find.text('Broken light in the hallway.'), findsOneWidget);
    await _back(tester);

    // ---- Room conditions: create and publish an initial record ----
    await _tapVisible(tester, find.text('Room conditions'));
    expect(find.text('Santos Family'), findsOneWidget);
    await _tapVisible(tester, find.text('New condition record'));
    expect(find.text('New room condition record'), findsOneWidget);
    expect(find.text('Occupancy group'), findsOneWidget);
    await _tapVisible(tester, find.text('Add item'));
    await tester.enterText(find.byType(TextField).at(1), 'Electric fan');
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Publish'));
    expect(find.text('Lim Family'), findsOneWidget);
    expect(find.text('Awaiting Acknowledgment'), findsNWidgets(2));
    await _back(tester);

    // ---- Closed-group receivables ----
    await _tapVisible(tester, find.text('Closed groups & receivables'));
    expect(find.text('Cruz Family'), findsOneWidget);
    expect(find.text('₱2,000.00'), findsWidgets);
    await _back(tester);

    // ---- Notifications: mark all read ----
    await _tapVisible(tester, find.text('Notifications'));
    expect(find.text('2 unread notifications'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('All caught up'), findsOneWidget);
    await _back(tester);

    // ---- Profile & settings: update display name ----
    await _tapVisible(tester, find.text('Profile & settings'));
    expect(find.text('Profile & settings'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Nena Reyes'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Nena Reyes Updated');
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Save changes'));
    expect(find.text('Profile updated.'), findsOneWidget);
    await _back(tester);
    // The More list was scrolled to the account tile; reopen the profile to
    // confirm the saved name is shown in the editable field.
    await _tapVisible(tester, find.text('Profile & settings'));
    expect(
      find.widgetWithText(TextField, 'Nena Reyes Updated'),
      findsOneWidget,
    );
  });

  testWidgets('owner removes an additional tenant from the group', (
    WidgetTester tester,
  ) async {
    await _pumpOwnerDemo(tester);
    await _openGroup101(tester);

    await _tapVisible(tester, find.byTooltip('Remove member'));
    expect(find.text('Remove member?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Remove member'),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('Members (1)'), findsOneWidget);
    expect(find.text('Jomar Santos removed from the group.'), findsOneWidget);
    expect(find.textContaining('Left '), findsOneWidget);
    expect(find.byTooltip('Remove member'), findsNothing);
  });

  testWidgets(
    'owner replaces the designated tenant with an active additional tenant',
    (WidgetTester tester) async {
      await _pumpOwnerDemo(tester);
      await _openGroup101(tester);

      await _tapVisible(tester, find.text('Replace Designated Tenant'));
      expect(find.byType(SimpleDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Jomar Santos'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 200));

      expect(find.text('Members (1)'), findsOneWidget);
      expect(
        find.textContaining('is now the Designated Tenant'),
        findsOneWidget,
      );
      expect(find.text('Replace Designated Tenant'), findsNothing);
      expect(find.textContaining('Left '), findsOneWidget);
      expect(find.text('Former Designated Tenant'), findsOneWidget);
      expect(find.text('Designated Tenant'), findsOneWidget);
    },
  );

  testWidgets('tenant demo uses the shared notifications center and profile', (
    WidgetTester tester,
  ) async {
    final MockDatabase db = MockDatabase();
    final AppSession session = AppSession(
      authRepository: MockAuthRepository(db),
    );
    session.bootstrap();
    await tester.pumpWidget(RenTellApp(session: session, database: db));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    await tester.ensureVisible(find.text('Tenant demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tenant demo'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('TENANT DASHBOARD'), findsOneWidget);

    await tester.tap(find.byTooltip('Notifications').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('2 unread notifications'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('All caught up'), findsOneWidget);
    await _back(tester);

    await tester.tap(find.byIcon(Icons.grid_view_outlined).last);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('Mika Santos'), findsOneWidget);
    await _tapVisible(tester, find.text('Profile & settings'));
    expect(find.widgetWithText(TextField, 'Mika Santos'), findsOneWidget);
    await _tapVisible(tester, find.text('Sign out'));
    expect(find.text('GET STARTED AS'), findsOneWidget);
  });
}
