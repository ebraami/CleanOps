import 'dart:async';

import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

String formatAssignmentRelativeTime(DateTime value, {DateTime? now}) {
  final difference = value.difference(now ?? DateTime.now());
  final future = difference > Duration.zero;
  final duration = difference.abs();
  if (duration.inSeconds < 60) {
    return future ? 'in less than a minute' : 'Just now';
  }
  final int amount;
  final String unit;
  if (duration.inDays >= 1) {
    amount = duration.inDays;
    unit = 'day';
  } else if (duration.inHours >= 1) {
    amount = duration.inHours;
    unit = 'hour';
  } else {
    amount = duration.inMinutes;
    unit = 'minute';
  }
  final phrase = '$amount $unit${amount == 1 ? '' : 's'}';
  return future ? 'in $phrase' : '$phrase ago';
}

class AssignmentRelativeTime extends StatefulWidget {
  const AssignmentRelativeTime({required this.value, this.now, super.key});
  final DateTime value;
  final DateTime Function()? now;

  @override
  State<AssignmentRelativeTime> createState() => _AssignmentRelativeTimeState();
}

class _AssignmentRelativeTimeState extends State<AssignmentRelativeTime> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    formatAssignmentRelativeTime(widget.value, now: widget.now?.call()),
    style: AppTextStyles.caption,
  );
}
