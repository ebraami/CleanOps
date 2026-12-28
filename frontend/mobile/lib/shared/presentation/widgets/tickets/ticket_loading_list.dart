import 'package:flutter/material.dart';

class SharedTicketLoadingList extends StatelessWidget {
  const SharedTicketLoadingList({
    this.count = 3,
    this.padding = const EdgeInsets.fromLTRB(24, 8, 24, 24),
    super.key,
  });

  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ListView.separated(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: padding,
    itemCount: count,
    separatorBuilder: (_, _) => const SizedBox(height: 12),
    itemBuilder: (_, _) => Container(
      height: 132,
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF3),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
  );
}
