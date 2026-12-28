import 'dart:math' as math;

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/max_width_box.dart';
import 'package:flutter/material.dart';

class AuthGradientShell extends StatelessWidget {
  const AuthGradientShell({
    required this.child,
    this.bottomNavigationBar,
    this.scrollController,
    super.key,
  });

  final Widget child;
  final Widget? bottomNavigationBar;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: bottomNavigationBar,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.white, AppColors.authGradientBottom],
          ),
        ),
        child: SafeArea(
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                controller: scrollController,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.symmetric(
                  horizontal: (MediaQuery.sizeOf(context).width * .062)
                      .clamp(16, 24)
                      .toDouble(),
                  vertical: 16,
                ),
                child: MaxWidthBox(
                  maxWidth: 342,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, constraints.maxHeight - 32),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
