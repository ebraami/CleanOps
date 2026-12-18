import 'dart:async';

import 'package:clean_ops/features/splash/presentation/view/widgets/splash_view_body.dart';
import 'package:flutter/material.dart';

class SplashView extends StatefulWidget {
  const SplashView({
    this.onFinished,
    this.onResolveSession,
    super.key,
  });

  final VoidCallback? onFinished;
  final Future<void> Function()? onResolveSession;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.onFinished != null) {
      _timer = Timer(const Duration(milliseconds: 1400), widget.onFinished!);
    } else if (widget.onResolveSession != null) {
      _timer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) {
          widget.onResolveSession!.call();
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SplashViewBody();
}
