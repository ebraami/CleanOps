import 'package:flutter/material.dart';

class TicketLoadingCard extends StatelessWidget {
  const TicketLoadingCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 158,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFECEFF5)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Skeleton(width: .72, height: 14),
        SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _Skeleton(width: .85, height: 22)),
            SizedBox(width: 8),
            Expanded(child: _Skeleton(width: .6, height: 22)),
          ],
        ),
        SizedBox(height: 12),
        _Skeleton(width: 1, height: 34),
        Spacer(),
        _Skeleton(width: .36, height: 10),
      ],
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: width,
    alignment: Alignment.centerLeft,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE7EBF1),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}
