import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/app/app.dart';
import 'package:rentell/app/state/app_session.dart';
import 'package:rentell/core/widgets/billing_period_card.dart';
import 'package:rentell/data/models/incident.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  final MockDatabase db = MockDatabase();
  final AppSession session = AppSession(authRepository: MockAuthRepository(db));
  session.bootstrap();
  await tester.pumpWidget(RenTellApp(session: session, database: db));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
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

Future<void> _loginDemoTenant(WidgetTester tester) async {
  await _pumpApp(tester);
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  await tester.ensureVisible(find.text('Tenant demo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tenant demo'));
  await tester.pumpAndSettle(const Duration(milliseconds: 300));
  expect(find.text('TENANT DASHBOARD'), findsOneWidget);
}

Future<void> _loginTenantWithCredentials(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await _pumpApp(tester);
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
  expect(find.text('Welcome back'), findsOneWidget);
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.pumpAndSettle();
  await _tapVisible(tester, find.text('Log in'));
  expect(find.text('TENANT DASHBOARD'), findsOneWidget);
}

void main() {
  testWidgets(
    'tenant demo views the shared ledger and payment history read-only',
    (WidgetTester tester) async {
      await _loginDemoTenant(tester);

      await tester.tap(find.text('Payments'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('OUTSTANDING BALANCE'), findsOneWidget);
      expect(find.byType(BillingPeriodCard), findsNWidgets(2));

      await tester.tap(find.byType(BillingPeriodCard).first);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Billing period'), findsOneWidget);
      expect(find.text('Partially Paid'), findsOneWidget);
      expect(find.textContaining('Shared group ledger'), findsOneWidget);
      expect(find.text('Payment history'), findsOneWidget);
      expect(find.text('Recorded'), findsOneWidget);
      // Tenant ledger is strictly read-only.
      expect(find.text('Record payment'), findsNothing);
      expect(find.text('Void payment'), findsNothing);
      expect(find.text('Record replacement'), findsNothing);

      await _back(tester);
      expect(find.text('OUTSTANDING BALANCE'), findsOneWidget);
    },
  );

  testWidgets(
    'tenant demo filters, creates, and views household concern reports',
    (WidgetTester tester) async {
      await _loginDemoTenant(tester);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Household reports'), findsOneWidget);
      expect(find.text('Leaking faucet in the comfort room.'), findsOneWidget);

      // Filter to In Progress.
      await tester.tap(find.text('In Progress').first);
      await tester.pumpAndSettle();
      expect(find.text('Leaking faucet in the comfort room.'), findsOneWidget);
      expect(find.text('Loose window lock in the bedroom.'), findsNothing);
      await tester.tap(find.text('All').first);
      await tester.pumpAndSettle();
      expect(find.text('Loose window lock in the bedroom.'), findsOneWidget);

      // Create a new concern for the auto-assigned active group.
      await _tapVisible(tester, find.text('Report a concern').first);
      expect(find.text('Report a concern'), findsOneWidget);
      expect(find.text('Santos Family'), findsOneWidget);
      expect(find.text('Room 101'), findsOneWidget);

      await _tapVisible(tester, find.byType(DropdownButton<IncidentCategory>));
      await tester.tap(find.text('Maintenance / Repair').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).at(1),
        'Kitchen sink is leaking.',
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Submit report'));

      expect(find.text('Household reports'), findsOneWidget);
      expect(find.text('Concern report submitted.'), findsOneWidget);
      expect(find.text('Kitchen sink is leaking.'), findsOneWidget);

      await _tapVisible(tester, find.text('Kitchen sink is leaking.'));
      expect(find.text('Concern report'), findsOneWidget);
      expect(find.text('Kitchen sink is leaking.'), findsOneWidget);
      expect(find.text('Timeline'), findsOneWidget);
      expect(find.textContaining('Report submitted.'), findsOneWidget);
      // Tenants cannot change status or edit submitted reports.
      expect(find.text('Update status'), findsNothing);
      await _back(tester);
      expect(find.text('Household reports'), findsOneWidget);
    },
  );

  testWidgets(
    'designated tenant views and acknowledges the published room condition',
    (WidgetTester tester) async {
      await _loginDemoTenant(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));

      expect(find.text('Needs your action'), findsOneWidget);
      expect(find.text('Acknowledge room condition'), findsOneWidget);
      await _tapVisible(tester, find.text('Review & acknowledge'));

      expect(find.text('Room condition'), findsOneWidget);
      expect(find.text('Awaiting Acknowledgment'), findsOneWidget);
      expect(find.text('Electric fan'), findsOneWidget);
      expect(find.text('Wooden chair'), findsOneWidget);
      expect(find.text('Minor scratch on the seat.'), findsOneWidget);
      expect(
        find.textContaining('Acknowledged confirms review only'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextField),
        'All items match what we saw at move-in.',
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Acknowledge room condition'));

      expect(find.text('Acknowledge room condition?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Acknowledge'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.text('Room condition acknowledged.'), findsOneWidget);
      expect(find.text('Acknowledged'), findsOneWidget);
      expect(
        find.textContaining('Acknowledged by the Designated Tenant'),
        findsOneWidget,
      );
      expect(
        find.text('All items match what we saw at move-in.'),
        findsOneWidget,
      );
      expect(find.text('Acknowledge room condition'), findsNothing);

      await _back(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Acknowledge room condition'), findsNothing);
      expect(find.text('Needs your action'), findsNothing);
    },
  );

  testWidgets(
    'designated tenant is told they cannot submit a move-out request',
    (WidgetTester tester) async {
      await _loginDemoTenant(tester);
      await tester.tap(find.byIcon(Icons.grid_view_outlined).last);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      await _tapVisible(tester, find.text('Move-out requests'));

      expect(
        find.textContaining('As the Designated Tenant, you cannot submit'),
        findsOneWidget,
      );
      expect(find.text('Request move-out'), findsNothing);
      expect(find.text('Your requests (0)'), findsOneWidget);
      expect(
        find.textContaining('No move-out requests are associated'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'additional tenant withdraws the pending request and submits a fresh Other-reason request',
    (WidgetTester tester) async {
      await _loginTenantWithCredentials(
        tester,
        email: 'jomar.santos@gmail.com',
        password: MockAuthRepository.demoPassword,
      );
      expect(find.text('Hello, Jomar'), findsOneWidget);
      // Additional Tenant sees the room condition read-only.
      expect(
        find.text('Room condition awaiting acknowledgment'),
        findsOneWidget,
      );
      expect(find.text('Acknowledge room condition'), findsNothing);
      // Dashboard surfaces the pending move-out request.
      expect(find.text('Move-out request pending review'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.grid_view_outlined).last);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      await _tapVisible(tester, find.text('Move-out requests'));
      expect(find.text('Your requests (1)'), findsOneWidget);
      expect(find.text('Pending Review'), findsOneWidget);
      expect(find.text('Request move-out'), findsNothing);

      await _tapVisible(
        tester,
        find.textContaining('Reason: Work or School Relocation'),
      );
      expect(find.text('Move-out request'), findsOneWidget);
      expect(find.text('Pending Review'), findsOneWidget);
      expect(find.text('Withdraw request'), findsOneWidget);
      expect(find.text('Timeline'), findsOneWidget);
      expect(find.text('Request submitted'), findsOneWidget);
      expect(find.text('“Request submitted.”'), findsOneWidget);

      await _tapVisible(tester, find.text('Withdraw request'));
      expect(find.text('Withdraw move-out request?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Withdraw request'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Move-out request withdrawn.'), findsOneWidget);
      expect(find.text('Withdrawn'), findsWidgets);
      expect(find.textContaining('Withdrawn by Tenant'), findsOneWidget);
      expect(find.text('Withdraw request'), findsNothing);

      await _back(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Your requests (1)'), findsOneWidget);
      expect(find.text('Request move-out'), findsOneWidget);

      await _tapVisible(tester, find.text('Request move-out'));
      expect(find.text('Request move-out'), findsOneWidget);
      expect(find.text('Santos Family'), findsOneWidget);
      expect(find.text('Room 101'), findsOneWidget);
      expect(find.text('Jomar Santos · Additional Tenant'), findsOneWidget);

      await _tapVisible(tester, find.byType(DropdownButton<String>));
      await tester.tap(find.text('Other').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Relocating abroad');
      await tester.enterText(
        find.byType(TextField).at(1),
        'New job starts next month.',
      );
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('Submit move-out request'));

      expect(find.text('Your requests (2)'), findsOneWidget);
      expect(
        find.text('Move-out request submitted for Owner review.'),
        findsOneWidget,
      );
      expect(find.text('Pending Review'), findsOneWidget);
      expect(find.text('Reason: Other — Relocating abroad'), findsOneWidget);
      expect(find.text('Request move-out'), findsNothing);
    },
  );
}
