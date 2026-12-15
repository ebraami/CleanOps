import 'package:flutter/material.dart';

class AuthInlineNotice extends StatelessWidget {
  const AuthInlineNotice({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final pending = message.toLowerCase().contains('approval');
    final color = pending ? const Color(0xFFF5A623) : const Color(0xFFE5484D);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pending ? const Color(0xFFFFF4E0) : const Color(0xFFFFF0F0),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: pending ? const Color(0xFF7A4A00) : color,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
