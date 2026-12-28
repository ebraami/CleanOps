class InviteCodeValidationModel {
  final bool valid;
  final String? companyId;
  final String? companyName;
  final int? remainingOpsManagers;
  final int? remainingTeamMembers;

  const InviteCodeValidationModel({
    required this.valid,
    this.companyId,
    this.companyName,
    this.remainingOpsManagers,
    this.remainingTeamMembers,
  });

  factory InviteCodeValidationModel.fromJson(Map<String, dynamic> json) {
    return InviteCodeValidationModel(
      valid: json['valid'] == true,
      companyId: json['companyId'] as String?,
      companyName: json['companyName'] as String?,
      remainingOpsManagers: (json['remainingOpsManagers'] as num?)?.toInt(),
      remainingTeamMembers: (json['remainingTeamMembers'] as num?)?.toInt(),
    );
  }
}
