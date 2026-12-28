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

void main() {
  testWidgets('splash then welcome screen after bootstrap', (
    WidgetTester tester,
  ) async {
    final MockDatabase db = MockDatabase();
    final AppSession session = AppSession(
      authRepository: MockAuthRepository(db),
    );
    session.bootstrap();

    await tester.pumpWidget(RenTellApp(session: session, database: db));
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.text('CONTINUE AS'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('Tenant'), findsOneWidget);
  });

  testWidgets('owner demo opens the owner dashboard', (
    WidgetTester tester,
  ) async {
    final MockDatabase db = MockDatabase();
    final AppSession session = AppSession(
      authRepository: MockAuthRepository(db),
    );
    session.bootstrap();

    await tester.pumpWidget(RenTellApp(session: session, database: db));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Owner'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('OWNER DASHBOARD'), findsOneWidget);
    expect(find.text('Pending move-out requests'), findsOneWidget);
    expect(find.text('Outstanding'), findsOneWidget);
  });

  testWidgets('tenant demo opens the tenant dashboard', (
    WidgetTester tester,
  ) async {
    final MockDatabase db = MockDatabase();
    final AppSession session = AppSession(
      authRepository: MockAuthRepository(db),
    );
    session.bootstrap();

    await tester.pumpWidget(RenTellApp(session: session, database: db));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    await tester.tap(find.text('Tenant'));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('TENANT DASHBOARD'), findsOneWidget);
    expect(find.text('SHARED BALANCE'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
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
