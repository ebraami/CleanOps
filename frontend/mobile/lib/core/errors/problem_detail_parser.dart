import 'dart:convert';

import 'package:dio/dio.dart';

class ProblemDetailInfo {
  final int? statusCode;
  final String? code;
  final String? title;
  final String? detail;
  final Map<String, String> fieldErrors;

  const ProblemDetailInfo({
    this.statusCode,
    this.code,
    this.title,
    this.detail,
    this.fieldErrors = const {},
  });
}

/// Parses RFC 7807 ProblemDetail payloads returned by the CleanOps backend.
class ProblemDetailParser {
  const ProblemDetailParser._();

  static ProblemDetailInfo? parse(DioException error) {
    dynamic responseData = error.response?.data;

    if (responseData is String && responseData.trim().isNotEmpty) {
      try {
        responseData = jsonDecode(responseData);
      } catch (_) {
        responseData = null;
      }
    }

    if (responseData is! Map) {
      return null;
    }

    final data = Map<String, dynamic>.from(responseData);
    final fieldErrors = <String, String>{};
    final rawFieldErrors = data['fieldErrors'] ?? data['errors'];

    if (rawFieldErrors is Map) {
      for (final entry in rawFieldErrors.entries) {
        fieldErrors[entry.key.toString()] = entry.value.toString();
      }
    } else if (rawFieldErrors is List) {
      for (final item in rawFieldErrors) {
        if (item is Map) {
          final field = item['field']?.toString();
          final message = item['message']?.toString();
          if (field != null && field.isNotEmpty && message != null) {
            fieldErrors[field] = message;
          }
        }
      }
    }

    return ProblemDetailInfo(
      statusCode: error.response?.statusCode ?? (data['status'] as num?)?.toInt(),
      code: data['code']?.toString(),
      title: data['title']?.toString(),
      detail: data['detail']?.toString(),
      fieldErrors: Map.unmodifiable(fieldErrors),
    );
  }
}
