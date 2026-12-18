class ApiFailure implements Exception {
  const ApiFailure({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => '$code: $message';
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.accountStatus,
    required this.authProvider,
    this.phone,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final String accountStatus;
  final String authProvider;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'PA';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id']?.toString() ?? '',
    fullName: json['fullName']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    phone: json['phone']?.toString(),
    role: json['role']?.toString() ?? '',
    accountStatus: json['accountStatus']?.toString() ?? '',
    authProvider: json['authProvider']?.toString() ?? 'LOCAL',
  );
}

class LoginResponse {
  const LoginResponse({required this.accessToken, required this.user});

  final String accessToken;
  final AdminUser user;

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};
    return LoginResponse(
      accessToken: json['accessToken']?.toString() ?? '',
      user: AdminUser.fromJson(userMap),
    );
  }
}

class PlatformStats {
  const PlatformStats({
    required this.totalCompanies,
    required this.activeCompanies,
    required this.pendingApplicationsCount,
    required this.citizens,
    required this.opsManagers,
    required this.teamMembers,
    required this.companyManagers,
    required this.totalReports,
    required this.resolvedReports,
    required this.pendingAiReports,
    required this.openBacklogCount,
    required this.resolutionRatePct,
    required this.activeCategoriesCount,
    required this.openFeedbackCount,
    required this.inReviewFeedbackCount,
    required this.resolvedFeedbackCount,
  });

  final int totalCompanies;
  final int activeCompanies;
  final int pendingApplicationsCount;
  final int citizens;
  final int opsManagers;
  final int teamMembers;
  final int companyManagers;
  final int totalReports;
  final int resolvedReports;
  final int pendingAiReports;
  final int openBacklogCount;
  final double resolutionRatePct;
  final int activeCategoriesCount;
  final int openFeedbackCount;
  final int inReviewFeedbackCount;
  final int resolvedFeedbackCount;

  factory PlatformStats.fromJson(Map<String, dynamic> json) => PlatformStats(
    totalCompanies: _asInt(json['totalCompanies']),
    activeCompanies: _asInt(json['activeCompanies']),
    pendingApplicationsCount: _asInt(json['pendingApplicationsCount']),
    citizens: _asInt(json['citizens']),
    opsManagers: _asInt(json['opsManagers']),
    teamMembers: _asInt(json['teamMembers']),
    companyManagers: _asInt(json['companyManagers']),
    totalReports: _asInt(json['totalReports']),
    resolvedReports: _asInt(json['resolvedReports']),
    pendingAiReports: _asInt(json['pendingAiReports']),
    openBacklogCount: _asInt(json['openBacklogCount']),
    resolutionRatePct: _asDouble(json['resolutionRatePct']),
    activeCategoriesCount: _asInt(json['activeCategoriesCount']),
    openFeedbackCount: _asInt(json['openFeedbackCount']),
    inReviewFeedbackCount: _asInt(json['inReviewFeedbackCount']),
    resolvedFeedbackCount: _asInt(json['resolvedFeedbackCount']),
  );
}

class ApplicationItem {
  const ApplicationItem({
    required this.id,
    required this.applicantId,
    required this.applicantName,
    required this.applicantEmail,
    required this.companyName,
    required this.regionName,
    required this.headquartersAddress,
    required this.description,
    required this.registrationNo,
    required this.contactEmail,
    required this.contactPhone,
    required this.maxOpsManagers,
    required this.maxTeamMembers,
    required this.status,
    required this.submittedAt,
    this.rejectionReason,
    this.reviewedAt,
  });

  final String id;
  final String applicantId;
  final String applicantName;
  final String applicantEmail;
  final String companyName;
  final String regionName;
  final String headquartersAddress;
  final String description;
  final String registrationNo;
  final String contactEmail;
  final String contactPhone;
  final int maxOpsManagers;
  final int maxTeamMembers;
  final String status;
  final String? rejectionReason;
  final DateTime submittedAt;
  final DateTime? reviewedAt;

  bool get isPending => status == 'PENDING';

  factory ApplicationItem.fromJson(Map<String, dynamic> json) {
    final applicant = json['applicant'] is Map
        ? Map<String, dynamic>.from(json['applicant'] as Map)
        : const <String, dynamic>{};
    return ApplicationItem(
      id: json['id']?.toString() ?? '',
      applicantId: applicant['id']?.toString() ?? '',
      applicantName: applicant['fullName']?.toString() ?? 'Unknown Applicant',
      applicantEmail: applicant['email']?.toString() ?? '',
      companyName: json['companyName']?.toString() ?? '',
      regionName: json['regionName']?.toString() ?? '',
      headquartersAddress: json['headquartersAddress']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      registrationNo: json['registrationNo']?.toString() ?? '',
      contactEmail: json['contactEmail']?.toString() ?? '',
      contactPhone: json['contactPhone']?.toString() ?? '',
      maxOpsManagers: _asInt(json['maxOpsManagers']),
      maxTeamMembers: _asInt(json['maxTeamMembers']),
      status: json['status']?.toString() ?? 'PENDING',
      rejectionReason: json['rejectionReason']?.toString(),
      submittedAt: _asDateTime(json['submittedAt']) ?? DateTime.now(),
      reviewedAt: _asDateTime(json['reviewedAt']),
    );
  }
}

class ApprovalResult {
  const ApprovalResult({
    required this.application,
    required this.companyId,
    required this.companyName,
    required this.inviteCode,
  });

  final ApplicationItem application;
  final String companyId;
  final String companyName;
  final String inviteCode;

  factory ApprovalResult.fromJson(Map<String, dynamic> json) {
    final appMap = json['application'] is Map
        ? Map<String, dynamic>.from(json['application'] as Map)
        : const <String, dynamic>{};
    final companyMap = json['company'] is Map
        ? Map<String, dynamic>.from(json['company'] as Map)
        : const <String, dynamic>{};
    return ApprovalResult(
      application: ApplicationItem.fromJson(appMap),
      companyId: companyMap['id']?.toString() ?? '',
      companyName: companyMap['name']?.toString() ?? '',
      inviteCode: companyMap['inviteCode']?.toString() ?? '',
    );
  }
}

class CompanyItem {
  const CompanyItem({
    required this.id,
    required this.name,
    required this.regionName,
    required this.registrationNo,
    required this.contactEmail,
    required this.contactPhone,
    required this.maxOpsManagers,
    required this.maxTeamMembers,
    required this.active,
    required this.occupiedOpsManagers,
    required this.occupiedTeamMembers,
    required this.activeTeamsCount,
    this.createdAt,
    this.inviteCode,
  });

  final String id;
  final String name;
  final String regionName;
  final String registrationNo;
  final String contactEmail;
  final String contactPhone;
  final int maxOpsManagers;
  final int maxTeamMembers;
  final bool active;
  final int occupiedOpsManagers;
  final int occupiedTeamMembers;
  final int activeTeamsCount;
  final DateTime? createdAt;
  final String? inviteCode;

  bool get isSetupMode => activeTeamsCount == 0;

  factory CompanyItem.fromJson(Map<String, dynamic> json) => CompanyItem(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    regionName: json['regionName']?.toString() ?? '',
    registrationNo: json['registrationNo']?.toString() ?? '',
    contactEmail: json['contactEmail']?.toString() ?? '',
    contactPhone: json['contactPhone']?.toString() ?? '',
    maxOpsManagers: _asInt(json['maxOpsManagers']),
    maxTeamMembers: _asInt(json['maxTeamMembers']),
    active: json['active'] == true,
    occupiedOpsManagers: _asInt(json['occupiedOpsManagers']),
    occupiedTeamMembers: _asInt(json['occupiedTeamMembers']),
    activeTeamsCount: _asInt(json['activeTeamsCount']),
    createdAt: _asDateTime(json['createdAt']),
    inviteCode: json['inviteCode']?.toString(),
  );
}

class WasteCategory {
  const WasteCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.active,
  });

  final String id;
  final String name;
  final String description;
  final bool active;

  factory WasteCategory.fromJson(Map<String, dynamic> json) => WasteCategory(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    active: json['active'] != false,
  );
}

class FeedbackTicket {
  const FeedbackTicket({
    required this.id,
    required this.createdBy,
    required this.ticketType,
    required this.subject,
    required this.description,
    required this.status,
    required this.createdAt,
    this.reportId,
    this.reviewedBy,
    this.resolvedAt,
    this.resolutionNote,
  });

  final String id;
  final String createdBy;
  final String? reportId;
  final String ticketType;
  final String subject;
  final String description;
  final String status;
  final DateTime createdAt;
  final String? reviewedBy;
  final DateTime? resolvedAt;
  final String? resolutionNote;

  bool get isGeneralFeedback =>
      ticketType == 'GENERAL_APP_FEEDBACK' && reportId == null;

  factory FeedbackTicket.fromJson(Map<String, dynamic> json) => FeedbackTicket(
    id: json['id']?.toString() ?? '',
    createdBy: json['createdBy']?.toString() ?? '',
    reportId: json['reportId']?.toString(),
    ticketType: json['ticketType']?.toString() ?? 'GENERAL_APP_FEEDBACK',
    subject: json['subject']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    status: json['status']?.toString() ?? 'OPEN',
    createdAt: _asDateTime(json['createdAt']) ?? DateTime.now(),
    reviewedBy: json['reviewedBy']?.toString(),
    resolvedAt: _asDateTime(json['resolvedAt']),
    resolutionNote: json['resolutionNote']?.toString(),
  );
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? _asDateTime(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

String formatDateShort(DateTime? date) {
  if (date == null) return '—';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = months[date.month - 1];
  return '${date.day} $month ${date.year}';
}

String formatDateTime(DateTime? date) {
  if (date == null) return '—';
  final h = date.hour.toString().padLeft(2, '0');
  final m = date.minute.toString().padLeft(2, '0');
  return '${formatDateShort(date)}, $h:$m';
}

String formatRelativeTime(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return formatDateShort(date);
}
