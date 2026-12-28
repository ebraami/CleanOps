import 'package:flutter/material.dart';

class ReportStatusPill extends StatelessWidget {
  const ReportStatusPill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final normalized = label.toUpperCase().replaceAll('_', ' ');
    final (background, border, foreground) = switch (normalized) {
      'SUBMITTED' || 'PENDING AI' => (
        const Color(0xFFFFF4E0),
        const Color(0xFFF5A623),
        const Color(0xFF7A4A00),
      ),
      'ANALYZED' || 'ASSIGNED' => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      'IN PROGRESS' => (
        const Color(0xFFFFF4E8),
        const Color(0xFFF58220),
        const Color(0xFFB85A0C),
      ),
      'PENDING REVIEW' => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      'RESOLVED' => (
        const Color(0xFFE8F5EA),
        const Color(0xFF2E9B3E),
        const Color(0xFF1E6B2B),
      ),
      'REOPENED' => (
        const Color(0xFFFDEEEA),
        const Color(0xFFF0705A),
        const Color(0xFFA63A27),
      ),
      _ => (
        const Color(0xFFF0F2F5),
        const Color(0xFFA0A7B4),
        const Color(0xFF4B5563),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        softWrap: true,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
