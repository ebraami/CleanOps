import 'package:flutter/widgets.dart';

/// Shared validation bounds kept aligned with Spring Boot DTO constraints.
abstract final class FieldLimits {
  static const int companyNameMin = 2;
  static const int companyNameMax = 180;
  static const int regionNameMin = 2;
  static const int regionNameMax = 120;
  static const int reportDescriptionMax = 2000;
  static const int ticketSubjectMin = 3;
  static const int ticketSubjectMax = 200;
  static const int ticketDescriptionMin = 5;
  static const int ticketDescriptionMax = 5000;
  static const int resolutionNoteMax = 5000;
  static const int reviewNotesMax = 5000;
  static const int passwordMaxUtf8Bytes = 72;
}

/// Grapheme-safe initials helper.
/// "QA Ops Manager" -> "QO", "Ebraam" -> "E", empty -> "?".
String initialsFromName(String? name) {
  final cleaned = name?.trim() ?? '';
  if (cleaned.isEmpty) return '?';
  final parts = cleaned
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first.toUpperCase();
  if (parts.length == 1) return first;
  final second = parts[1].characters.first.toUpperCase();
  return '$first$second';
}

/// Formats relative elapsed time consistently across all roles.
String formatRelativeTime(
  DateTime timestamp, {
  DateTime? now,
  String prefix = '',
}) {
  final ref = now ?? DateTime.now();
  final elapsed = ref.difference(timestamp);
  final head = prefix.isEmpty ? '' : '$prefix ';
  if (elapsed.isNegative || elapsed.inMinutes < 1) {
    return '${head}just now';
  }
  if (elapsed.inHours < 1) {
    final m = elapsed.inMinutes;
    return '$head$m ${m == 1 ? 'min' : 'mins'} ago';
  }
  if (elapsed.inDays < 1) {
    final h = elapsed.inHours;
    return '$head$h ${h == 1 ? 'hour' : 'hours'} ago';
  }
  final d = elapsed.inDays;
  return '$head$d ${d == 1 ? 'day' : 'days'} ago';
}
