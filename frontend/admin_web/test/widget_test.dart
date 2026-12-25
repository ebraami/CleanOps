import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/network/admin_api_client.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminApi extends AdminApiClient {
  String roleToReturn = 'PLATFORM_ADMIN';
  String? lastRejectionReason;
  String? lastResolutionNote;
  String? updatedFullName;
  String? updatedPhone;

  final List<ApplicationItem> applications = [
    ApplicationItem(
      id: 'app-1',
      applicantId: 'u-app-1',
      applicantName: 'Karim Adel',
      applicantEmail: 'karim@greenwave.eg',
      companyName: 'GreenWave Waste Services',
      regionName: 'Nasr City',
      headquartersAddress: '14 Abbas El-Akkad St',
      description: 'Municipal waste collection and recycling',
      registrationNo: 'CR-2026-881',
      contactEmail: 'ops@greenwave.eg',
      contactPhone: '+201001112233',
      maxOpsManagers: 3,
      maxTeamMembers: 20,
      status: 'PENDING',
      submittedAt: DateTime(2026, 12, 15, 10, 0),
    ),
  ];

  final List<CompanyItem> companies = [
    const CompanyItem(
      id: 'comp-1',
      name: 'Delta Clean Co.',
      inviteCode: 'DELTA2026',
      regionName: 'Maadi',
      registrationNo: 'CR-2026-102',
      contactEmail: 'info@deltaclean.eg',
      contactPhone: '+201009998877',
      maxOpsManagers: 4,
      maxTeamMembers: 30,
      active: true,
      occupiedOpsManagers: 1,
      occupiedTeamMembers: 6,
      activeTeamsCount: 0,
    ),
  ];

  final List<WasteCategory> categories = [
    const WasteCategory(
      id: 'cat-1',
      name: 'Plastic',
      description: 'Bottles, bags, packaging',
      active: true,
    ),
    const WasteCategory(
      id: 'cat-inactive',
      name: 'Inactive Glass',
      description: 'Archived category',
      active: false,
    ),
  ];

  final List<FeedbackTicket> tickets = [
    FeedbackTicket(
      id: 't-1',
      createdBy: 'citizen-uuid-1',
      ticketType: 'GENERAL_APP_FEEDBACK',
      subject: 'Faster photo upload',
      description: 'Would love a progress bar on upload.',
      status: 'OPEN',
      createdAt: DateTime(2026, 12, 18, 9, 0),
    ),
  ];

  @override
  Future<LoginResponse> login({
    required String email,
    required String password,
  }) async {
    return LoginResponse(
      accessToken: 'jwt-admin-token',
      user: AdminUser(
        id: 'admin-1',
        fullName: 'Ebraam Admin',
        email: email,
        phone: '+201000000001',
        role: roleToReturn,
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
      ),
    );
  }

  @override
  Future<PlatformStats> getPlatformStats() async => const PlatformStats(
    totalCompanies: 1,
    activeCompanies: 1,
    pendingApplicationsCount: 1,
    citizens: 42,
    opsManagers: 2,
    teamMembers: 8,
    companyManagers: 1,
    totalReports: 120,
    resolvedReports: 90,
    pendingAiReports: 3,
    openBacklogCount: 30,
    resolutionRatePct: 75.0,
    activeCategoriesCount: 5,
    openFeedbackCount: 1,
    inReviewFeedbackCount: 0,
    resolvedFeedbackCount: 4,
  );

  @override
  Future<List<ApplicationItem>> listApplications({String? status}) async {
    if (status == null || status == 'ALL') return List.of(applications);
    return applications.where((a) => a.status == status).toList();
  }

  @override
  Future<ApprovalResult> approveApplication(String applicationId) async {
    final idx = applications.indexWhere((a) => a.id == applicationId);
    final old = applications[idx];
    final approved = ApplicationItem(
      id: old.id,
      applicantId: old.applicantId,
      applicantName: old.applicantName,
      applicantEmail: old.applicantEmail,
      companyName: old.companyName,
      regionName: old.regionName,
      headquartersAddress: old.headquartersAddress,
      description: old.description,
      registrationNo: old.registrationNo,
      contactEmail: old.contactEmail,
      contactPhone: old.contactPhone,
      maxOpsManagers: old.maxOpsManagers,
      maxTeamMembers: old.maxTeamMembers,
      status: 'APPROVED',
      submittedAt: old.submittedAt,
      reviewedAt: DateTime(2026, 12, 18, 12, 0),
    );
    applications[idx] = approved;
    return ApprovalResult(
      application: approved,
      companyId: 'comp-new',
      companyName: old.companyName,
      inviteCode: 'GW2026CODE',
    );
  }

  @override
  Future<ApplicationItem> rejectApplication(
    String applicationId, {
    required String rejectionReason,
  }) async {
    lastRejectionReason = rejectionReason;
    final idx = applications.indexWhere((a) => a.id == applicationId);
    final old = applications[idx];
    final rejected = ApplicationItem(
      id: old.id,
      applicantId: old.applicantId,
      applicantName: old.applicantName,
      applicantEmail: old.applicantEmail,
      companyName: old.companyName,
      regionName: old.regionName,
      headquartersAddress: old.headquartersAddress,
      description: old.description,
      registrationNo: old.registrationNo,
      contactEmail: old.contactEmail,
      contactPhone: old.contactPhone,
      maxOpsManagers: old.maxOpsManagers,
      maxTeamMembers: old.maxTeamMembers,
      status: 'REJECTED',
      rejectionReason: rejectionReason,
      submittedAt: old.submittedAt,
      reviewedAt: DateTime(2026, 12, 18, 12, 0),
    );
    applications[idx] = rejected;
    return rejected;
  }

  @override
  Future<List<CompanyItem>> listCompanies({bool? active, String? search}) async =>
      List.of(companies);

  @override
  Future<List<WasteCategory>> listCategories() async =>
      List.of(categories);

  @override
  Future<WasteCategory> createCategory({
    required String name,
    String? description,
    bool active = true,
  }) async {
    final created = WasteCategory(
      id: 'cat-new',
      name: name,
      description: description ?? '',
      active: active,
    );
    categories.add(created);
    return created;
  }

  @override
  Future<FeedbackTicket> claimTicket(String ticketId) async {
    final idx = tickets.indexWhere((t) => t.id == ticketId);
    final old = tickets[idx];
    final updated = FeedbackTicket(
      id: old.id,
      createdBy: old.createdBy,
      ticketType: old.ticketType,
      subject: old.subject,
      description: old.description,
      status: 'IN_REVIEW',
      createdAt: old.createdAt,
      reviewedBy: 'admin-1',
    );
    tickets[idx] = updated;
    return updated;
  }

  @override
  Future<FeedbackTicket> resolveTicket(
    String ticketId, {
    required String resolutionNote,
  }) async {
    lastResolutionNote = resolutionNote;
    final idx = tickets.indexWhere((t) => t.id == ticketId);
    final old = tickets[idx];
    final updated = FeedbackTicket(
      id: old.id,
      createdBy: old.createdBy,
      ticketType: old.ticketType,
      subject: old.subject,
      description: old.description,
      status: 'RESOLVED',
      createdAt: old.createdAt,
      reviewedBy: 'admin-1',
      resolvedAt: DateTime(2026, 12, 18, 14, 0),
      resolutionNote: resolutionNote,
    );
    tickets[idx] = updated;
    return updated;
  }

  @override
  Future<List<FeedbackTicket>> listFeedbackTickets() async => List.of(tickets);

  @override
  Future<AdminUser> updateMe({required String fullName, String? phone}) async {
    updatedFullName = fullName;
    updatedPhone = phone;
    return AdminUser(
      id: 'admin-1',
      fullName: fullName,
      email: 'admin@cleanops.io',
      phone: phone,
      role: 'PLATFORM_ADMIN',
      accountStatus: 'ACTIVE',
      authProvider: 'LOCAL',
    );
  }
}

void main() {
  void setDesktopSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('validates login fields and blocks mobile roles with RBAC_ACCESS_DENIED', (
    tester,
  ) async {
    setDesktopSize(tester);
    final api = _FakeAdminApi()..roleToReturn = 'CITIZEN';
    await tester.pumpWidget(CleanOpsAdminApp(session: AdminSession(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'citizen@cleanops.io',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('RBAC_ACCESS_DENIED'), findsOneWidget);
  });

  testWidgets('admin navigates across overview, applications, companies, categories, tickets, profile', (
    tester,
  ) async {
    setDesktopSize(tester);
    final api = _FakeAdminApi();
    final session = AdminSession(api: api);
    await tester.pumpWidget(CleanOpsAdminApp(session: session));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@cleanops.io',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'CleanOps123!');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Platform Overview'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('GreenWave Waste Services'), findsOneWidget);
    expect(find.text('Faster photo upload'), findsOneWidget);

    // Applications -> Review -> Reject validation
    await tester.tap(find.text('Applications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review →'));
    await tester.pumpAndSettle();
    expect(find.text('Application Detail'), findsOneWidget);
    await tester.ensureVisible(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject Application'));
    await tester.pumpAndSettle();
    expect(find.text('Rejection reason is required'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Missing registration certificate',
    );
    await tester.tap(find.text('Reject Application'));
    await tester.pumpAndSettle();
    expect(api.lastRejectionReason, 'Missing registration certificate');

    // Companies -> Setup Mode pill
    await tester.tap(find.text('Companies'));
    await tester.pumpAndSettle();
    expect(find.text('Delta Clean Co.'), findsOneWidget);
    expect(find.text('Setup Mode'), findsOneWidget);
    expect(find.text('DELTA2026'), findsOneWidget);

    // Categories -> validation
    await tester.tap(find.text('Waste Categories'));
    await tester.pumpAndSettle();
    expect(find.text('Plastic'), findsOneWidget);
    expect(find.text('Inactive Glass'), findsOneWidget);
    await tester.tap(find.text('New Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Category'));
    await tester.pumpAndSettle();
    expect(find.text('Name is required (max 100 characters)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Tickets -> Claim -> Resolve
    await tester.tap(find.text('Feedback Tickets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claim Ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolve Ticket'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Added upload progress bar to roadmap.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Resolve Ticket').last);
    await tester.pumpAndSettle();
    expect(api.lastResolutionNote, 'Added upload progress bar to roadmap.');

    // Profile -> Save disabled until edited
    await tester.tap(find.text('Admin Profile'));
    await tester.pumpAndSettle();
    final saveButtonBefore = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save Changes'),
    );
    expect(saveButtonBefore.onPressed, isNull);
    await tester.enterText(find.byType(TextFormField).at(0), 'Lead Admin');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(api.updatedFullName, 'Lead Admin');
  });
}
