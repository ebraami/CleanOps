import 'dart:async';

import '../models/company_area.dart';
import '../models/company_profile.dart';
import '../models/company_report.dart';
import '../models/company_staff.dart';
import '../models/company_team.dart';
import '../models/company_ticket.dart';

abstract class CompanyManagerRepository {
  // Dashboard & Company Profile

  Future<CompanyProfile> getCompanyProfile();

  Future<void> updateCompanyProfile(CompanyProfile profile);

  Future<String> regenerateInviteCode();

  // Staff Management

  Future<List<CompanyStaff>> getStaff();

  Future<void> approveStaff({required String staffId, String? teamId});

  Future<void> rejectStaff(String staffId);

  Future<void> updateStaff({
    required String staffId,
    String? teamId,
    CompanyStaffStatus? status,
  });

  // Teams Management

  Future<List<CompanyTeam>> getTeams();

  Future<void> createTeam({
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  });

  Future<void> updateTeam({
    required String teamId,
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  });

  Future<void> activateTeam(String teamId);

  Future<void> deactivateTeam(String teamId);

  // Areas Management

  Future<void> saveTeamArea({
    required String teamId,
    required CompanyArea area,
  });

  // Reports (Read Only)

  Future<List<CompanyReport>> getReports();

  Future<CompanyReport> getReportById(String reportId);

  // Tickets Management

  Future<List<CompanyTicket>> getEscalatedTickets();

  Future<void> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  });

  // Data Updates

  Stream<void> watchChanges();
}
