import 'package:clean_ops/features/company/data/datasources/company_manager_mock_data_source.dart';
import 'package:clean_ops/features/company/data/models/company_area.dart';
import 'package:clean_ops/features/company/data/models/company_staff.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CompanyManagerMockDataSource dataSource;
  late MockCompanyManagerRepository repository;

  setUp(() {
    dataSource = CompanyManagerMockDataSource.seeded();
    repository = MockCompanyManagerRepository(dataSource);
  });

  tearDown(() async {
    await repository.dispose();
  });

  Matcher companyError(String code) {
    return isA<CompanyManagerException>().having(
      (error) => error.code,
      'error code',
      code,
    );
  }

  test('loads seeded company profile with correct occupied counts', () async {
    final profile = await repository.getCompanyProfile();

    expect(profile.id, 'company-001');
    expect(profile.name, 'Green Cairo Cleaning Services');
    expect(profile.occupiedOpsManagers, 3);
    expect(profile.occupiedTeamMembers, 3);
    expect(profile.activeTeamsCount, 1);
  });

  test('returns staff and teams as immutable lists', () async {
    final staff = await repository.getStaff();
    final teams = await repository.getTeams();

    expect(staff.length, 7);
    expect(teams.length, 2);

    expect(() => staff.clear(), throwsUnsupportedError);

    expect(() => teams.clear(), throwsUnsupportedError);
  });

  test('updates company profile without changing invite code or ID', () async {
    final original = await repository.getCompanyProfile();

    final updated = original.copyWith(
      name: 'Updated Green Cairo',
      regionName: 'Cairo',
      maxOpsManagers: 5,
      maxTeamMembers: 15,
    );

    await repository.updateCompanyProfile(updated);

    final result = await repository.getCompanyProfile();

    expect(result.id, original.id);
    expect(result.name, 'Updated Green Cairo');
    expect(result.regionName, 'Cairo');
    expect(result.maxOpsManagers, 5);
    expect(result.maxTeamMembers, 15);
    expect(result.inviteCode, original.inviteCode);
    expect(result.occupiedOpsManagers, 3);
    expect(result.occupiedTeamMembers, 3);
  });

  test('rejects company capacity below occupied Operations Managers', () async {
    final profile = await repository.getCompanyProfile();

    final updated = profile.copyWith(maxOpsManagers: 2);

    await expectLater(
      repository.updateCompanyProfile(updated),
      throwsA(companyError('CAPACITY_EXCEEDED')),
    );
  });

  test('rejects company capacity below occupied Team Members', () async {
    final profile = await repository.getCompanyProfile();

    final updated = profile.copyWith(maxTeamMembers: 2);

    await expectLater(
      repository.updateCompanyProfile(updated),
      throwsA(companyError('CAPACITY_EXCEEDED')),
    );
  });

  test('rejects capacity limits below one', () async {
    final profile = await repository.getCompanyProfile();

    final updated = profile.copyWith(maxOpsManagers: 0, maxTeamMembers: 0);

    await expectLater(
      repository.updateCompanyProfile(updated),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('regenerates invite code and saves it in the profile', () async {
    final original = await repository.getCompanyProfile();

    final newCode = await repository.regenerateInviteCode();

    final updated = await repository.getCompanyProfile();

    expect(newCode, startsWith('GC-OPS-'));
    expect(newCode, isNot(original.inviteCode));
    expect(updated.inviteCode, newCode);
  });

  test('approves a pending Operations Manager into company pool', () async {
    await repository.approveStaff(staffId: 'staff-003');

    final staff = await repository.getStaff();
    final approved = staff.firstWhere((item) => item.id == 'staff-003');

    final profile = await repository.getCompanyProfile();

    expect(approved.status, CompanyStaffStatus.active);
    expect(approved.teamId, isNull);
    expect(approved.approvedAt, isNotNull);
    expect(profile.occupiedOpsManagers, 3);
  });

  test('rejects approval of a non-pending staff member', () async {
    await expectLater(
      repository.approveStaff(staffId: 'staff-001'),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('requires a team when approving a Team Member', () async {
    await expectLater(
      repository.approveStaff(staffId: 'staff-006'),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('allows assigning a Team Member to an inactive setup team (#130)', () async {
    await repository.approveStaff(staffId: 'staff-006', teamId: 'team-002');
    final staff = await repository.getStaff();
    final approved = staff.firstWhere((item) => item.id == 'staff-006');
    expect(approved.status, CompanyStaffStatus.active);
    expect(approved.teamId, 'team-002');
  });

  test('approves a Team Member and refreshes team counts', () async {
    await repository.approveStaff(staffId: 'staff-006', teamId: 'team-001');

    final staff = await repository.getStaff();
    final approved = staff.firstWhere((item) => item.id == 'staff-006');

    final teams = await repository.getTeams();
    final team = teams.firstWhere((item) => item.id == 'team-001');

    expect(approved.status, CompanyStaffStatus.active);
    expect(approved.teamId, 'team-001');
    expect(approved.teamName, 'Nasr City Team');
    expect(approved.approvedAt, isNotNull);

    expect(team.activeMembersCount, 3);
    expect(team.pendingMembersCount, 0);
  });

  test('rejects Team Member approval when team capacity is full', () async {
    final team = dataSource.findTeam('team-001')!;

    dataSource.saveTeam(
      CompanyTeam(
        id: team.id,
        name: team.name,
        status: team.status,
        maxMembers: 3,
        activeMembersCount: 2,
        pendingMembersCount: 1,
        operationsManager: team.operationsManager,
        area: team.area,
      ),
    );

    await expectLater(
      repository.approveStaff(staffId: 'staff-006', teamId: 'team-001'),
      throwsA(companyError('CAPACITY_EXCEEDED')),
    );
  });

  test(
    'rejects Operations Manager approval when company capacity is full',
    () async {
      dataSource.saveStaff(
        CompanyStaff(
          id: 'staff-extra',
          fullName: 'Extra Manager',
          email: 'extra.manager@example.com',
          role: CompanyStaffRole.operationsManager,
          status: CompanyStaffStatus.pendingApproval,
        ),
      );

      await expectLater(
        repository.approveStaff(staffId: 'staff-003'),
        throwsA(companyError('CAPACITY_EXCEEDED')),
      );
    },
  );

  test(
    'rejects pending staff application and refreshes profile counts',
    () async {
      await repository.rejectStaff('staff-003');

      final staff = await repository.getStaff();
      final rejected = staff.firstWhere((item) => item.id == 'staff-003');

      final profile = await repository.getCompanyProfile();

      expect(rejected.status, CompanyStaffStatus.rejected);
      expect(rejected.rejectedAt, isNotNull);
      expect(profile.occupiedOpsManagers, 2);
    },
  );

  test('rejects an already active staff application', () async {
    await expectLater(
      repository.rejectStaff('staff-001'),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('creates a new inactive team and assigns its manager', () async {
    await repository.createTeam(
      name: 'New Cairo Team',
      operationsManagerId: 'staff-002',
      maxMembers: 5,
    );

    final teams = await repository.getTeams();
    final created = teams.firstWhere((item) => item.id == 'team-1');

    final staff = await repository.getStaff();
    final manager = staff.firstWhere((item) => item.id == 'staff-002');

    expect(created.name, 'New Cairo Team');
    expect(created.status, CompanyTeamStatus.inactive);
    expect(created.maxMembers, 5);

    expect(manager.teamId, created.id);
    expect(manager.teamName, created.name);
  });

  test('trims team name when creating a team', () async {
    await repository.createTeam(
      name: '  New Team  ',
      operationsManagerId: 'staff-002',
      maxMembers: 5,
    );

    final teams = await repository.getTeams();
    final created = teams.firstWhere((item) => item.id == 'team-1');

    expect(created.name, 'New Team');
  });

  test('rejects creating a team with empty name', () async {
    await expectLater(
      repository.createTeam(
        name: '   ',
        operationsManagerId: 'staff-002',
        maxMembers: 5,
      ),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('rejects creating a team with invalid capacity', () async {
    await expectLater(
      repository.createTeam(
        name: 'New Team',
        operationsManagerId: 'staff-002',
        maxMembers: 0,
      ),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('rejects assigning a manager who already has a team', () async {
    await expectLater(
      repository.createTeam(
        name: 'Another Team',
        operationsManagerId: 'staff-001',
        maxMembers: 5,
      ),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('rejects assigning a pending Operations Manager to a team', () async {
    await expectLater(
      repository.createTeam(
        name: 'Another Team',
        operationsManagerId: 'staff-003',
        maxMembers: 5,
      ),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('updates team details and changes its Operations Manager', () async {
    await repository.updateTeam(
      teamId: 'team-001',
      name: 'Updated Nasr City Team',
      operationsManagerId: 'staff-002',
      maxMembers: 10,
    );

    final teams = await repository.getTeams();
    final updatedTeam = teams.firstWhere((item) => item.id == 'team-001');

    final staff = await repository.getStaff();

    final oldManager = staff.firstWhere((item) => item.id == 'staff-001');

    final newManager = staff.firstWhere((item) => item.id == 'staff-002');

    final member = staff.firstWhere((item) => item.id == 'staff-004');

    expect(updatedTeam.name, 'Updated Nasr City Team');
    expect(updatedTeam.maxMembers, 10);
    expect(updatedTeam.operationsManager?.id, 'staff-002');

    expect(oldManager.teamId, isNull);
    expect(newManager.teamId, 'team-001');
    expect(newManager.teamName, 'Updated Nasr City Team');

    expect(member.teamId, 'team-001');
    expect(member.teamName, 'Updated Nasr City Team');
  });

  test('rejects lowering team capacity below occupied members', () async {
    await expectLater(
      repository.updateTeam(
        teamId: 'team-001',
        name: 'Nasr City Team',
        operationsManagerId: 'staff-001',
        maxMembers: 2,
      ),
      throwsA(companyError('CAPACITY_EXCEEDED')),
    );
  });

  test('rejects updating a team with empty name', () async {
    await expectLater(
      repository.updateTeam(
        teamId: 'team-001',
        name: '  ',
        operationsManagerId: 'staff-001',
        maxMembers: 8,
      ),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('rejects activating a team without a paired area', () async {
    final setupDataSource = CompanyManagerMockDataSource.seeded(
      setupMode: true,
    );

    final setupRepository = MockCompanyManagerRepository(setupDataSource);

    addTearDown(setupRepository.dispose);

    await expectLater(
      setupRepository.activateTeam('team-001'),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('activates a setup team after assigning its area', () async {
    final setupDataSource = CompanyManagerMockDataSource.seeded(
      setupMode: true,
    );

    final setupRepository = MockCompanyManagerRepository(setupDataSource);

    addTearDown(setupRepository.dispose);

    await setupRepository.saveTeamArea(
      teamId: 'team-001',
      area: CompanyArea(
        id: 'area-new',
        name: 'Nasr City Area',
        latitude: 30.0561,
        longitude: 31.3300,
        radiusKm: 2.5,
      ),
    );

    await setupRepository.activateTeam('team-001');

    final teams = await setupRepository.getTeams();
    final team = teams.firstWhere((item) => item.id == 'team-001');

    final profile = await setupRepository.getCompanyProfile();

    expect(team.status, CompanyTeamStatus.active);
    expect(team.area?.name, 'Nasr City Area');
    expect(team.activeMembersCount, 2);
    expect(profile.activeTeamsCount, 1);
  });

  test('rejects saving an area with empty name', () async {
    await expectLater(
      repository.saveTeamArea(
        teamId: 'team-001',
        area: CompanyArea(
          id: 'area-invalid',
          name: '  ',
          latitude: 30,
          longitude: 31,
          radiusKm: 2,
        ),
      ),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('rejects saving an area with invalid radius', () async {
    await expectLater(
      repository.saveTeamArea(
        teamId: 'team-001',
        area: CompanyArea(
          id: 'area-invalid',
          name: 'Test Area',
          latitude: 30,
          longitude: 31,
          radiusKm: 0,
        ),
      ),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('loads reports as read-only data', () async {
    final reports = await repository.getReports();

    expect(reports.length, 3);
    expect(
      reports.map((report) => report.id),
      containsAll(['report-001', 'report-002', 'report-003']),
    );

    expect(() => reports.clear(), throwsUnsupportedError);
  });

  test('gets report by ID', () async {
    final report = await repository.getReportById('report-001');

    expect(report.id, 'report-001');
    expect(report.categoryName, 'Accumulated Waste');
  });

  test('throws when report ID does not exist', () async {
    await expectLater(
      repository.getReportById('missing-report'),
      throwsA(isA<StateError>()),
    );
  });

  test('loads escalated tickets only', () async {
    final tickets = await repository.getEscalatedTickets();

    expect(tickets.length, 1);
    expect(tickets.single.id, 'ticket-001');
  });

  test('resolves an escalated ticket and saves resolution note', () async {
    await repository.resolveTicket(
      ticketId: 'ticket-001',
      resolutionNote: '  The issue has been investigated and resolved.  ',
    );

    final tickets = await repository.getEscalatedTickets();

    expect(tickets, isEmpty);

    final ticket = dataSource.findTicket('ticket-001')!;

    expect(ticket.status.name, 'resolved');
    expect(
      ticket.resolutionNote,
      'The issue has been investigated and resolved.',
    );
    expect(ticket.resolvedAt, isNotNull);
  });

  test('rejects resolving a ticket with an empty note', () async {
    await expectLater(
      repository.resolveTicket(ticketId: 'ticket-001', resolutionNote: '   '),
      throwsA(companyError('VALIDATION_ERROR')),
    );
  });

  test('rejects resolving a missing ticket', () async {
    await expectLater(
      repository.resolveTicket(
        ticketId: 'missing-ticket',
        resolutionNote: 'Resolved',
      ),
      throwsA(companyError('STATE_CONFLICT')),
    );
  });

  test('notifies listeners after successful changes', () async {
    final notifications = <void>[];

    final subscription = repository.watchChanges().listen(notifications.add);

    await repository.updateCompanyProfile(
      (await repository.getCompanyProfile()).copyWith(name: 'Updated Company'),
    );

    await repository.rejectStaff('staff-003');

    await repository.saveTeamArea(
      teamId: 'team-001',
      area: CompanyArea(
        id: 'area-updated',
        name: 'Updated Area',
        latitude: 30,
        longitude: 31,
        radiusKm: 3,
      ),
    );

    await repository.resolveTicket(
      ticketId: 'ticket-001',
      resolutionNote: 'Resolved successfully',
    );

    await Future<void>.delayed(Duration.zero);

    expect(notifications.length, 4);

    await subscription.cancel();
  });
}
