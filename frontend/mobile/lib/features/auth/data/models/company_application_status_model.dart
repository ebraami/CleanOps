class CompanyApplicationStatusModel {
  final String id;
  final String status;
  final String companyName;
  final String regionName;
  final String? submittedAt;
  final String? reviewedAt;
  final String? rejectionReason;

  const CompanyApplicationStatusModel({
    required this.id,
    required this.status,
    required this.companyName,
    required this.regionName,
    this.submittedAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  factory CompanyApplicationStatusModel.fromJson(Map<String, dynamic> json) {
    return CompanyApplicationStatusModel(
      id: json['id'].toString(),
      status: json['status']?.toString() ?? 'PENDING',
      companyName: json['companyName']?.toString() ?? '',
      regionName: json['regionName']?.toString() ?? '',
      submittedAt: json['submittedAt']?.toString(),
      reviewedAt: json['reviewedAt']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
    );
  }
}
