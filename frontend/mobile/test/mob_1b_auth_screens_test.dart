import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/company_application_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_staff_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/invite_code_status.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_role_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    configureDependencies();
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('Role selection renders all 3 role cards', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthRoleSelectionView()));
    await tester.pump();

    expect(find.text('Citizen'), findsOneWidget);
    expect(find.text('Company Staff'), findsOneWidget);
    expect(find.text('Cleaning Company'), findsOneWidget);
  });

  testWidgets('StaffRoleSelector responds to taps between roles', (
    tester,
  ) async {
    String selected = 'OPERATIONS_MANAGER';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => StaffRoleSelector(
              selectedRole: selected,
              onChanged: (next) => setState(() => selected = next),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Team Member'));
    await tester.pump();

    expect(selected, 'TEAM_MEMBER');
  });

  testWidgets('StaffSignupView resets invite code after 409 capacity banner', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StaffSignupView(
          onValidateInviteCode: (_) async => InviteCodeStatus.valid,
          onRegister: (_) async => const StaffSignupResult(
            status: StaffSignupResultStatus.capacityExceeded,
            message: 'No remaining capacity for TEAM_MEMBER',
          ),
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'GC-2026-CAIRO');
    await tester.pump(const Duration(milliseconds: 500));

    await tester.enterText(fields.at(1), 'Ebraam Staff');
    await tester.enterText(fields.at(2), 'staff@cleanops.test');
    await tester.enterText(fields.at(4), 'Password123!');
    await tester.enterText(fields.at(5), 'Password123!');
    await tester.pump();

    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Try another invite code'), findsOneWidget);

    await tester.ensureVisible(find.text('Try another invite code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try another invite code'));
    await tester.pumpAndSettle();

    expect(find.text('Try another invite code'), findsNothing);
  });

  testWidgets('CompanyApplicationView capacity steppers enforce minimum 1', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CompanyApplicationView()));
    await tester.pump();

    expect(find.text('1'), findsNWidgets(2));

    await tester.ensureVisible(find.text('+').first);
    await tester.tap(find.text('+').first);
    await tester.pump();

    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('−').first);
    await tester.pump();

    expect(find.text('1'), findsNWidgets(2));
  });

  testWidgets(
    'PendingCompanyView shows withdraw confirm modal and rejected reason',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PendingCompanyView(
            initialData: PendingCompanyDisplayData(
              companyName: 'GreenCairo',
              regionName: 'Cairo Governorate',
              submittedAt: '16 Dec 2026',
              status: 'PENDING',
            ),
          ),
        ),
      );

      expect(find.text('GreenCairo'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);

      await tester.ensureVisible(find.text('Withdraw Application'));
      await tester.tap(find.text('Withdraw Application'));
      await tester.pumpAndSettle();

      expect(find.text('Withdraw Application?'), findsOneWidget);
      expect(find.text('Keep Application'), findsOneWidget);
      expect(find.text('Withdraw'), findsOneWidget);

      await tester.tap(find.text('Keep Application'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        const MaterialApp(
          home: PendingCompanyView(
            initialData: PendingCompanyDisplayData(
              companyName: 'Rejected Co',
              regionName: 'Giza',
              submittedAt: '16 Dec 2026',
              status: 'REJECTED',
              rejectionReason: 'Incomplete license registration',
            ),
          ),
        ),
      );

      expect(find.text('REJECTED'), findsOneWidget);
      expect(
        find.textContaining('Incomplete license registration'),
        findsOneWidget,
      );
      expect(find.text('Withdraw Application'), findsNothing);
    },
  );

  testWidgets('PendingStaffView shows pending toast on Check Status', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PendingStaffView()));
    await tester.pump();

    expect(find.text('Awaiting Company\nManager Approval'), findsOneWidget);

    await tester.tap(find.text('Check Status'));
    await tester.pump();

    expect(
      find.text('Still awaiting approval. Check again later.'),
      findsOneWidget,
    );
  });
}
