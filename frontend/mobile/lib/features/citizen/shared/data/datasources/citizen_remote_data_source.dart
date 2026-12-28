import 'dart:typed_data';

import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/citizen/shared/data/models/area_not_served_exception.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:dio/dio.dart';

class CitizenAreaStatsDto {
  const CitizenAreaStatsDto({
    required this.areaId,
    required this.areaName,
    required this.totalReports,
    required this.resolvedReports,
    required this.activeReports,
    required this.resolutionRatePct,
    required this.avgCleanupHours,
  });

  final String areaId;
  final String areaName;
  final int totalReports;
  final int resolvedReports;
  final int activeReports;
  final double resolutionRatePct;
  final double avgCleanupHours;

  factory CitizenAreaStatsDto.fromJson(Map<String, dynamic> json) =>
      CitizenAreaStatsDto(
        areaId: json['areaId']?.toString() ?? '',
        areaName: json['areaName']?.toString() ?? 'Your Area',
        totalReports: _asInt(json['totalReports']),
        resolvedReports: _asInt(json['resolvedReports']),
        activeReports: _asInt(json['activeReports']),
        resolutionRatePct: _asDouble(json['resolutionRatePct']) ?? 0,
        avgCleanupHours: _asDouble(json['avgCleanupHours']) ?? 0,
      );
}

class StorageUploadGrantDto {
  const StorageUploadGrantDto({
    required this.signedUploadUrl,
    required this.publicPhotoUrl,
    required this.objectPath,
    required this.expiresInSeconds,
  });

  final String signedUploadUrl;
  final String publicPhotoUrl;
  final String objectPath;
  final int expiresInSeconds;

  factory StorageUploadGrantDto.fromJson(Map<String, dynamic> json) =>
      StorageUploadGrantDto(
        signedUploadUrl: json['signedUploadUrl']?.toString() ?? '',
        publicPhotoUrl: json['publicPhotoUrl']?.toString() ?? '',
        objectPath: json['objectPath']?.toString() ?? '',
        expiresInSeconds: _asInt(json['expiresInSeconds']),
      );
}

abstract class CitizenRemoteDataSource {
  Future<CitizenAreaStatsDto> fetchAreaStats();

  Future<List<CitizenReport>> fetchReports();

  Future<CitizenReport> fetchReportById(String reportId);

  Future<String> uploadReportPhotoBytes(
    Uint8List bytes, {
    required String contentType,
  });

  Future<CitizenReport> createReport({
    required double latitude,
    required double longitude,
    required String addressText,
    required String photoUrl,
    String? description,
  });

  Future<CitizenReport> updateReport(
    String reportId, {
    double? latitude,
    double? longitude,
    String? addressText,
    String? photoUrl,
    String? description,
  });

  Future<CitizenReport> cancelReport(String reportId);

  Future<CitizenReport> reopenReport(String reportId);

  Future<List<CitizenTicket>> fetchTickets();

  Future<CitizenTicket> createTicket({
    required CitizenTicketType ticketType,
    required String subject,
    required String description,
    String? reportId,
  });

  Future<CitizenTicket> updateTicket(
    String ticketId, {
    required String subject,
    required String description,
  });

  Future<CitizenTicket> cancelTicket(String ticketId);

  Future<CitizenTicket> confirmTicketResolution(
    String ticketId, {
    required bool confirmed,
  });
}

class CitizenRemoteDataSourceImpl implements CitizenRemoteDataSource {
  CitizenRemoteDataSourceImpl({
    required this.apiConsumer,
    Dio? uploadDio,
  }) : _uploadDio =
           uploadDio ??
           Dio(
             BaseOptions(
               connectTimeout: ApiEndpoint.connectTimeout,
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 30),
             ),
           );

  final ApiConsumer apiConsumer;
  final Dio _uploadDio;

  @override
  Future<CitizenAreaStatsDto> fetchAreaStats() async {
    final response = await apiConsumer.get(ApiEndpoint.areaStats);
    return CitizenAreaStatsDto.fromJson(_asMap(response.data));
  }

  @override
  Future<List<CitizenReport>> fetchReports() async {
    final response = await apiConsumer.get(ApiEndpoint.reports);
    final rawList = response.data is List ? response.data as List : const [];
    return rawList
        .whereType<Map>()
        .map((entry) => parseReportJson(Map<String, dynamic>.from(entry)))
        .toList();
  }

  @override
  Future<CitizenReport> fetchReportById(String reportId) async {
    final response = await apiConsumer.get('${ApiEndpoint.reports}/$reportId');
    return parseReportJson(_asMap(response.data));
  }

  @override
  Future<String> uploadReportPhotoBytes(
    Uint8List bytes, {
    required String contentType,
  }) async {
    final grantResponse = await apiConsumer.post(
      ApiEndpoint.storageUploadGrant,
      data: {
        'purpose': 'REPORT_BEFORE',
        'contentType': contentType,
      },
    );
    final grant = StorageUploadGrantDto.fromJson(_asMap(grantResponse.data));
    if (grant.signedUploadUrl.isEmpty || grant.publicPhotoUrl.isEmpty) {
      throw StateError('Storage upload grant response was incomplete.');
    }

    await _uploadDio.put<void>(
      grant.signedUploadUrl,
      data: Stream.fromIterable(<List<int>>[bytes]),
      options: Options(
        headers: {
          Headers.contentTypeHeader: contentType,
          Headers.contentLengthHeader: bytes.length,
        },
        responseType: ResponseType.plain,
      ),
    );
    return grant.publicPhotoUrl;
  }

  @override
  Future<CitizenReport> createReport({
    required double latitude,
    required double longitude,
    required String addressText,
    required String photoUrl,
    String? description,
  }) async {
    try {
      final response = await apiConsumer.post(
        ApiEndpoint.reports,
        data: {
          'latitude': latitude,
          'longitude': longitude,
          'addressText': addressText,
          'photoUrl': photoUrl,
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
      );
      return parseReportJson(_asMap(response.data));
    } on DioException catch (error) {
      _rethrowIfAreaNotServed(error);
      rethrow;
    }
  }

  @override
  Future<CitizenReport> updateReport(
    String reportId, {
    double? latitude,
    double? longitude,
    String? addressText,
    String? photoUrl,
    String? description,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (addressText != null) 'addressText': addressText,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (description != null) 'description': description,
      };
      final response = await apiConsumer.patch(
        '${ApiEndpoint.reports}/$reportId',
        data: payload,
      );
      return parseReportJson(_asMap(response.data));
    } on DioException catch (error) {
      _rethrowIfAreaNotServed(error);
      rethrow;
    }
  }

  @override
  Future<CitizenReport> cancelReport(String reportId) async {
    final response = await apiConsumer.delete(
      '${ApiEndpoint.reports}/$reportId',
    );
    return parseReportJson(_asMap(response.data));
  }

  @override
  Future<CitizenReport> reopenReport(String reportId) async {
    final response = await apiConsumer.post(
      '${ApiEndpoint.reports}/$reportId/reopen',
    );
    return parseReportJson(_asMap(response.data));
  }

  @override
  Future<List<CitizenTicket>> fetchTickets() async {
    final response = await apiConsumer.get(ApiEndpoint.tickets);
    final rawList = response.data is List ? response.data as List : const [];
    return rawList
        .whereType<Map>()
        .map((entry) => parseTicketJson(Map<String, dynamic>.from(entry)))
        .toList();
  }

  @override
  Future<CitizenTicket> createTicket({
    required CitizenTicketType ticketType,
    required String subject,
    required String description,
    String? reportId,
  }) async {
    final response = await apiConsumer.post(
      ApiEndpoint.tickets,
      data: {
        'ticketType': ticketType.label,
        if (ticketType == CitizenTicketType.reportIssue && reportId != null)
          'reportId': reportId,
        'subject': subject.trim(),
        'description': description.trim(),
      },
    );
    return parseTicketJson(_asMap(response.data));
  }

  @override
  Future<CitizenTicket> updateTicket(
    String ticketId, {
    required String subject,
    required String description,
  }) async {
    final response = await apiConsumer.patch(
      '${ApiEndpoint.tickets}/$ticketId',
      data: {
        'subject': subject.trim(),
        'description': description.trim(),
      },
    );
    return parseTicketJson(_asMap(response.data));
  }

  @override
  Future<CitizenTicket> cancelTicket(String ticketId) async {
    final response = await apiConsumer.delete(
      '${ApiEndpoint.tickets}/$ticketId',
    );
    return parseTicketJson(_asMap(response.data));
  }

  @override
  Future<CitizenTicket> confirmTicketResolution(
    String ticketId, {
    required bool confirmed,
  }) async {
    final response = await apiConsumer.post(
      '${ApiEndpoint.tickets}/$ticketId/confirm',
      data: {'confirmed': confirmed},
    );
    return parseTicketJson(_asMap(response.data));
  }

  static void _rethrowIfAreaNotServed(DioException error) {
    final status = error.response?.statusCode;
    final parsed = ProblemDetailParser.parse(error);
    if (status == 422 || parsed?.code == 'AREA_NOT_SERVED') {
      throw AreaNotServedException(parsed?.detail);
    }
  }

  static CitizenReport parseReportJson(Map<String, dynamic> json) {
    final location = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : const <String, dynamic>{};

    final rawProofs = json['proofs'] is List ? json['proofs'] as List : null;
    final proofs = <CleanupProof>[];
    String? approvedAfterPhotoUrl;
    if (rawProofs != null) {
      for (final item in rawProofs.whereType<Map>()) {
        final proofMap = Map<String, dynamic>.from(item);
        final reviewStatus = _parseProofStatus(
          proofMap['reviewStatus']?.toString(),
        );
        final photoUrl = proofMap['photoUrl']?.toString();
        if (reviewStatus == CleanupProofReviewStatus.approved &&
            photoUrl != null &&
            photoUrl.trim().isNotEmpty) {
          approvedAfterPhotoUrl = photoUrl.trim();
        }
        proofs.add(
          CleanupProof(
            reviewStatus: reviewStatus,
            completionNotes: proofMap['completionNotes']?.toString(),
            reviewedAt: _asDateTime(proofMap['reviewedAt']),
          ),
        );
      }
    }

    return CitizenReport(
      id: json['id']?.toString() ?? '',
      address: location['addressText']?.toString() ?? '',
      createdAt: _asDateTime(json['createdAt']) ?? DateTime.now(),
      status: CitizenReportStatus.fromWireValue(
        json['status']?.toString() ?? '',
      ),
      beforePhotoAsset: json['beforePhotoUrl']?.toString() ?? '',
      afterPhotoAsset: approvedAfterPhotoUrl,
      cleanupProofs: proofs.isEmpty ? null : proofs,
      areaName: location['areaName']?.toString(),
      latitude: _asDouble(location['latitude']),
      longitude: _asDouble(location['longitude']),
      description: json['description']?.toString(),
      categoryName: json['categoryName']?.toString(),
      severityLevel: json['severityLevel']?.toString(),
      severityScore: _asDouble(json['severityScore']),
      priority: json['priority']?.toString(),
    );
  }

  static CitizenTicket parseTicketJson(Map<String, dynamic> json) {
    final typeWire = json['ticketType']?.toString();
    final ticketType = typeWire == CitizenTicketType.reportIssue.label
        ? CitizenTicketType.reportIssue
        : CitizenTicketType.generalAppFeedback;

    final statusWire = json['status']?.toString() ?? '';
    final status = CitizenTicketStatus.values.firstWhere(
      (value) => value.label == statusWire,
      orElse: () => CitizenTicketStatus.open,
    );

    return CitizenTicket(
      id: json['id']?.toString() ?? '',
      ticketType: ticketType,
      subject: json['subject']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      createdAt: _asDateTime(json['createdAt']) ?? DateTime.now(),
      status: status,
      reportId: json['reportId']?.toString(),
      resolutionNote: json['resolutionNote']?.toString(),
      resolvedAt: _asDateTime(json['resolvedAt']),
    );
  }

  static CleanupProofReviewStatus _parseProofStatus(String? wire) {
    return CleanupProofReviewStatus.values.firstWhere(
      (value) => value.label == wire,
      orElse: () => CleanupProofReviewStatus.pending,
    );
  }
}

Map<String, dynamic> _asMap(Object? data) {
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  throw FormatException('Expected JSON object, got ${data.runtimeType}');
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double? _asDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _asDateTime(Object? value) {
  if (value == null) return null;
  final parsed = DateTime.tryParse(value.toString());
  return parsed?.toLocal();
}
