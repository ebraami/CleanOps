import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class SplashSessionLoader extends StatelessWidget {
  const SplashSessionLoader({required this.scale, super.key});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
              width: 28 * scale,
              height: 28 * scale,
              child: const CircularProgressIndicator(
                strokeWidth: 2.8,
                color: AppColors.orange,
                backgroundColor: Color(0xFFD9DEE7),
              ),
            ),
          SizedBox(height: 10 * scale),
          Text(
              l10n.checkingSession,
              textAlign: TextAlign.center,
              style: AppTextStyles.splashStatus,
            ),
        ],
    );
  }
}
