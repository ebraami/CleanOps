import 'dart:async';

import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

/// Relative labels for dashboard reports. Missing timestamps are displayed safely.
String dashboardRelativeTime(DateTime? timestamp, {DateTime? now}) {
  if (timestamp == null) return 'Time unavailable';
  final elapsed = (now ?? DateTime.now()).difference(timestamp);
  if (elapsed.isNegative) {
    final remaining = -elapsed;
    if (remaining.inSeconds < 60) return 'In less than a minute';
    if (remaining.inHours < 1) return 'In ${(remaining.inSeconds / 60).ceil()} min';
    if (remaining.inDays < 1) {
      final hours = (remaining.inMinutes / 60).ceil();
      return 'In $hours ${hours == 1 ? 'hour' : 'hours'}';
    }
    final days = (remaining.inHours / 24).ceil();
    return 'In $days ${days == 1 ? 'day' : 'days'}';
  }
  if (elapsed.inMinutes < 1) return 'Just now';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
  if (elapsed.inHours < 24) {
    final hours = elapsed.inHours;
    return '$hours ${hours == 1 ? 'hour' : 'hours'} ago';
  }
  final days = elapsed.inDays;
  return '$days ${days == 1 ? 'day' : 'days'} ago';
}

/// Updates only while mounted. Each visible label owns and cancels its timer.
class DashboardRelativeTime extends StatefulWidget {
  const DashboardRelativeTime({required this.timestamp, this.prefix = '', this.clock, super.key});
  final DateTime? timestamp;
  final String prefix;
  final DateTime Function()? clock;

  @override
  State<DashboardRelativeTime> createState() => _DashboardRelativeTimeState();
}

class _DashboardRelativeTimeState extends State<DashboardRelativeTime> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.timestamp == null) return;
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant DashboardRelativeTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timestamp != widget.timestamp) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    '${widget.prefix}${dashboardRelativeTime(widget.timestamp, now: widget.clock?.call())}',
    style: AppTextStyles.caption,
  );
}
